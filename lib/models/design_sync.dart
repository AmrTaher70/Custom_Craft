import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/services/cloud_designs.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/widgets.dart';

enum SyncState {
  /// Nobody is logged in, or the server cannot keep designs.
  off,
  waiting,
  running,
  done,
  offline,
  failed,

  /// The login has expired.
  loggedOut,
}

/// What is known about a design in the account.
class _Entry {
  const _Entry(this.revision, this.print, {this.isDeleted = false});

  _Entry.fromJson(List<dynamic> json)
      : this(json[0] as int, json[1] as String, isDeleted: json[2] as bool);

  /// The revision that was the same here and there.
  final int revision;

  /// What the design was like then.
  final String print;

  /// Whether the user deleted it here, and the account does not know yet.
  final bool isDeleted;

  List<Object> toJson() => [revision, print, isDeleted];
}

/// Keeps the designs on this device and in the account the same.
///
/// The device always comes first: everything works without a connection, and
/// changes are sent later. When a design was changed on two devices, both
/// versions stay.
class DesignSync extends ChangeNotifier {
  DesignSync({
    required SavedDesignsModel designs,
    required DesignStorage storage,
    required CloudDesigns? cloud,
    required bool Function(String id) isBeingEdited,
    required void Function(String id) onReplace,
  })  : _designs = designs,
        _storage = storage,
        _cloud = cloud,
        _isBeingEdited = isBeingEdited,
        _onReplace = onReplace {
    if (cloud == null) return;
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    designs
      ..onRemove = _onRemove
      ..addListener(_onChanged);
    _onChanged();
  }

  /// Changes are sent after a moment without new ones.
  static const _pause = Duration(seconds: 5);

  static const _firstRetry = Duration(seconds: 30);
  static const _lastRetry = Duration(minutes: 15);

  final SavedDesignsModel _designs;
  final DesignStorage _storage;
  final CloudDesigns? _cloud;

  /// Whether a design is in the studio, where it must not be replaced.
  final bool Function(String id) _isBeingEdited;

  /// Runs before a design is replaced or removed.
  final void Function(String id) _onReplace;

  AppLifecycleListener? _lifecycle;
  Timer? _timer;
  Duration _retry = _firstRetry;
  bool _isDisposed = false;
  Future<void>? _running;
  bool _isOutdated = false;

  /// Whether a newer version waits for the studio to close.
  bool _isPostponed = false;

  String? _owner;
  Future<Map<String, _Entry>>? _loading;

  SyncState _state = SyncState.off;
  SyncState get state => _state;

  DateTime? _doneAt;

  /// When everything was the same the last time.
  DateTime? get doneAt => _doneAt;

  int _skipped = 0;

  /// Designs in the account that need a newer version of the app.
  int get skipped => _skipped;

  /// Whether the designs in the account are not here yet.
  bool get isFirst =>
      _doneAt == null &&
      (_state == SyncState.waiting || _state == SyncState.running);

  void _set(SyncState state) {
    if (_isDisposed) return;
    _state = state;
    notifyListeners();
  }

  void _onChanged() {
    if (_designs.owner != _owner) {
      _owner = _designs.owner;
      _loading = null;
      _doneAt = null;
      _skipped = 0;
      _retry = _firstRetry;
      _timer?.cancel();
      _set(_canRun ? SyncState.waiting : SyncState.off);
    }
    if (!_canRun || _designs.isLoading) return;
    if (_running != null) {
      _isOutdated = true;
      return;
    }
    _wait(_doneAt == null ? Duration.zero : _pause);
  }

  /// The user logged in again after the login expired.
  void onLogin() {
    if (_state == SyncState.loggedOut) _wait(Duration.zero);
  }

  /// The app was opened again, perhaps after work on another device.
  void _onResume() {
    final doneAt = _doneAt;
    if (doneAt == null || DateTime.now().difference(doneAt) > _firstRetry) {
      run();
    }
  }

  bool get _canRun => _cloud != null && _owner != null && !_designs.isGuest;

  void _wait(Duration time) {
    if (_isDisposed) return;
    _timer?.cancel();
    _timer = Timer(time, run);
  }

  Future<Map<String, _Entry>> _ledgerOf(String owner) async {
    final json = await _storage.loadLedger(owner);
    if (json == null) return {};
    return {
      for (final MapEntry(:key, :value)
          in (jsonDecode(json) as Map<String, dynamic>).entries)
        key: _Entry.fromJson(value as List),
    };
  }

  Future<Map<String, _Entry>> get _ledger => _loading ??= _ledgerOf(_owner!);

  Future<void> _saveLedger(String owner, Map<String, _Entry> ledger) =>
      _storage.saveLedger(owner, jsonEncode(ledger));

  Future<void> _onRemove(String owner, String id) async {
    if (owner != _owner || !_canRun) return;
    final ledger = await _ledger;
    final entry = ledger[id];
    if (entry == null) return;
    ledger[id] = _Entry(entry.revision, entry.print, isDeleted: true);
    await _saveLedger(owner, ledger);
  }

  /// Compares everything with the account now.
  Future<void> run() async {
    if (_running != null) {
      _isOutdated = true;
      return _running;
    }
    if (!_canRun || _designs.isLoading || _isDisposed) return;
    _timer?.cancel();
    final owner = _owner!;
    _isOutdated = false;
    _isPostponed = false;
    _set(SyncState.running);
    final running = _run(owner);
    _running = running;
    final result = await running;
    _running = null;
    if (_isDisposed) return;
    if (_owner != owner) return _wait(Duration.zero);
    if (result == SyncState.done) {
      _doneAt = DateTime.now();
      _retry = _firstRetry;
      if (_isOutdated) {
        _wait(_pause);
      } else if (_isPostponed) {
        _wait(_firstRetry);
      }
    } else if (result != SyncState.loggedOut) {
      _wait(_retry);
      final next = _retry * 2;
      _retry = next < _lastRetry ? next : _lastRetry;
    }
    _set(result);
  }

  Future<SyncState> _run(String owner) async {
    try {
      final ledger = await _ledger;
      final revisions = await _cloud!.list();
      _skipped = 0;
      final ids = {
        ...revisions.keys,
        ...ledger.keys,
        for (final design in _designs.designs) design.id,
      };
      var hasFailed = false;
      for (final id in ids) {
        if (_owner != owner) return SyncState.waiting;
        try {
          await _syncOne(owner, id, revisions[id], ledger);
        } on _Left {
          rethrow;
        } catch (error) {
          if (error is ApiException &&
              (error.isOffline || error.isUnauthorized)) {
            rethrow;
          }
          // For example changed on another device since the list was made. The
          // others can still be sent, and this one next time.
          debugPrint('Could not sync the design $id: $error');
          hasFailed = true;
        }
      }
      if (hasFailed) return SyncState.failed;
      if (_owner == owner) await _forgetGuestDesigns(ledger);
      return SyncState.done;
    } on _Left {
      return SyncState.waiting;
    } on ApiException catch (error) {
      debugPrint('Could not sync: $error');
      return error.isOffline
          ? SyncState.offline
          : error.isUnauthorized
              ? SyncState.loggedOut
              : SyncState.failed;
    } catch (error) {
      debugPrint('Could not sync: $error');
      return SyncState.failed;
    }
  }

  Future<void> _syncOne(
    String owner,
    String id,
    int? revision,
    Map<String, _Entry> ledger,
  ) async {
    Future<void> note(_Entry? entry) async {
      if (entry == null) {
        ledger.remove(id);
      } else {
        // Deleted while it was being sent.
        final isDeleted = _owner == owner && _designs.design(id) == null;
        ledger[id] = isDeleted
            ? _Entry(entry.revision, entry.print, isDeleted: true)
            : entry;
      }
      await _saveLedger(owner, ledger);
    }

    final entry = ledger[id];
    final here = _designs.design(id);
    if (here == null && entry != null && entry.isDeleted) {
      if (revision == null) return note(null);
      if (revision == entry.revision) {
        _check(owner);
        await _cloud!.delete(id, revision);
        return note(null);
      }
      // Changed on another device after this one deleted it: it comes back.
    }

    // A project that this version cannot read must not be overwritten.
    if (here != null && here.isUnreadable) {
      _skipped++;
      return;
    }
    final print = here == null ? null : printOf(here);
    final hasChanged = here != null && print != entry?.print;

    if (revision == null) {
      if (here == null) return note(null);
      if (entry != null && !hasChanged) {
        // Deleted on another device.
        if (_postpones(id)) return;
        _check(owner);
        _onReplace(id);
        await _designs.removeFromAccount(id);
        return note(null);
      }
      return _send(owner, here, 0, note);
    }
    if (here != null && entry != null && revision == entry.revision) {
      if (hasChanged) await _send(owner, here, revision, note);
      return;
    }

    // The account has something newer.
    if (_postpones(id)) return;
    final fetched = await _fetch(owner, id);
    if (fetched == null) {
      _skipped++;
      return;
    }
    final (there, photos, newRevision) = fetched;
    final newEntry = _Entry(newRevision, printOf(there));
    if (here != null && print == newEntry.print) return note(newEntry);
    // Changed or opened while it was on its way: next time.
    _check(owner);
    if (_postpones(id)) return;
    if (!identical(_designs.design(id), here)) {
      _isOutdated = true;
      return;
    }
    if (hasChanged && !await _designs.duplicate(here)) {
      throw StateError('No room for both versions of $id');
    }
    _check(owner);
    _onReplace(id);
    await _designs.putFromAccount(there, photos);
    await note(newEntry);
  }

  bool _postpones(String id) {
    if (!_isBeingEdited(id)) return false;
    return _isPostponed = true;
  }

  Future<void> _send(
    String owner,
    SavedDesign design,
    int revision,
    Future<void> Function(_Entry entry) note,
  ) async {
    final files = {
      if (design.project != null) ...await _designs.photosOf(design),
      if (design.image case final image?) fileNameOf(image): image,
    };
    _check(owner);
    // Files first: a design must never point to one that is missing.
    final missing =
        files.isEmpty ? const <String>{} : await _cloud!.missing(files.keys);
    for (final file in missing) {
      _check(owner);
      if (files[file] case final bytes?) await _cloud!.storeFile(bytes);
    }
    _check(owner);
    final stored = await _cloud!.store(
      design.id,
      CloudDesign(
        revision: revision,
        project: design.project == null
            ? null
            : jsonEncode(design.project!.toJson()),
        name: design.givenName,
        folder: design.folder,
        picture: design.image == null ? null : fileNameOf(design.image!),
      ),
    );
    await note(_Entry(stored, printOf(design)));
  }

  /// Null when this version of the app cannot show the design.
  Future<(SavedDesign, Map<String, Uint8List>, int)?> _fetch(
    String owner,
    String id,
  ) async {
    _check(owner);
    final cloud = await _cloud!.fetch(id);
    final DesignDocument? project;
    final SavedDesign design;
    try {
      project = cloud.project == null
          ? null
          : DesignDocument.fromJson(
              jsonDecode(cloud.project!) as Map<String, dynamic>,
            );
      // Fails for a product that this version does not have.
      SavedDesign(id: id, project: project).product;
    } catch (error) {
      debugPrint('Could not read the design $id: $error');
      return null;
    }
    final photos = <String, Uint8List>{};
    for (final file in project?.imageFiles ?? const <String>{}) {
      _check(owner);
      photos[file] = await _cloud.fetchFile(file);
    }
    _check(owner);
    design = SavedDesign(
      id: id,
      image:
          cloud.picture == null ? null : await _cloud.fetchFile(cloud.picture!),
      project: project,
      givenName: cloud.name,
      folder: cloud.folder,
    );
    return (design, photos, cloud.revision);
  }

  /// The guest's copies go once the account has exactly the same.
  Future<void> _forgetGuestDesigns(Map<String, _Entry> ledger) async {
    for (final guest in _designs.allGuestDesigns) {
      final entry = ledger[guest.id];
      if (entry != null && !entry.isDeleted && entry.print == printOf(guest)) {
        await _designs.forgetGuestDesign(guest.id);
      }
    }
  }

  /// Requests carry the login of the moment they are sent, so nothing may be
  /// sent or stored for [owner] once someone else is logged in.
  void _check(String owner) {
    if (_isDisposed || _owner != owner || _designs.owner != owner) {
      throw const _Left();
    }
  }

  /// Two designs that look and are named the same have the same print. Every
  /// change of a project gives it another time.
  static String printOf(SavedDesign design) => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            design.project?.updatedAt.toUtc().toIso8601String(),
            design.givenName,
            design.folder,
            design.image == null ? null : fileNameOf(design.image!),
          ]),
        ),
      )
      .toString();

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    _lifecycle?.dispose();
    if (_cloud != null) _designs.removeListener(_onChanged);
    super.dispose();
  }
}

class _Left implements Exception {
  const _Left();
}
