import 'dart:convert';

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

class SavedDesign {
  const SavedDesign({
    required this.id,
    this.image,
    this.project,
    this.givenName,
    this.folder,
    this.isUnreadable = false,
  });

  final String id;

  /// Null for designs that were kept while they were made, and for which there
  /// was no time to take a picture.
  final Uint8List? image;

  /// The design itself, to continue editing. Null for designs that were saved
  /// as a picture only.
  final DesignDocument? project;

  /// Null until the user names the design.
  final String? givenName;

  /// The name of the folder that it is in, if any.
  final String? folder;

  /// Whether there is a [project] that this version of the app cannot read.
  final bool isUnreadable;

  /// What the design was made on. Null for designs without a project, of which
  /// that is not known, and for products that this app does not have.
  Product? get product =>
      project == null ? null : Catalog.current.find(project!.productId);

  String get name => givenName ?? product?.name ?? 'Design';

  /// The ids of designs without a project are the time they were made.
  DateTime get createdAt =>
      project?.createdAt ??
      DateTime.fromMicrosecondsSinceEpoch(int.tryParse(id) ?? 0);

  DateTime get editedAt => project?.updatedAt ?? createdAt;

  SavedDesign copyWith({
    String? id,
    Uint8List? image,
    DesignDocument? project,
    String? givenName,
    String? Function()? folder,
  }) =>
      SavedDesign(
        id: id ?? this.id,
        image: image ?? this.image,
        project: project ?? this.project,
        givenName: givenName ?? this.givenName,
        folder: folder == null ? this.folder : folder(),
        isUnreadable: project == null && isUnreadable,
      );
}

abstract interface class DesignStorage {
  /// The one that was edited last comes last.
  Future<List<SavedDesign>> load(String owner);

  /// Replaces an earlier design with the same id. [photos] are the photos in
  /// the design's project.
  Future<void> save(
    String owner,
    SavedDesign design, {
    Map<String, Uint8List> photos = const {},
  });

  /// Stores the name and the folder of a design that is already stored.
  Future<void> label(String owner, SavedDesign design);

  /// The photos of the design's project.
  Future<Map<String, Uint8List>> loadPhotos(String owner, SavedDesign design);

  Future<void> delete(String owner, String id);

  /// The names of all folders, empty ones too.
  Future<List<String>> loadFolders(String owner);
  Future<void> saveFolders(String owner, List<String> folders);

  /// What the owner's account is known to have, as JSON. Null at first.
  Future<String?> loadLedger(String owner);
  Future<void> saveLedger(String owner, String ledger);
}

/// Keeps designs on the device: IndexedDB in browsers, files elsewhere.
class HiveDesignStorage implements DesignStorage {
  /// [folder] is only for tests. Without it Hive finds the app's own folder.
  HiveDesignStorage({this.folder});

  final String? folder;

  late final Future<void> _ready = _prepare();

  Future<void> _prepare() async =>
      folder == null ? await Hive.initFlutter() : Hive.init(folder);

  // "designs" is older than projects and holds one picture for every design.
  late final Future<LazyBox<Uint8List>> _pictures = _open('designs');
  late final Future<LazyBox<String>> _projects = _open('projects');
  late final Future<LazyBox<Uint8List>> _photos = _open('project_photos');

  /// Names and folders, apart from the projects because designs that are only
  /// a picture have them too.
  late final Future<LazyBox<String>> _labels = _open('design_labels');
  late final Future<LazyBox<String>> _folders = _open('design_folders');
  late final Future<LazyBox<String>> _ledgers = _open('design_ledgers');

  Future<LazyBox<T>> _open<T>(String name) async {
    await _ready;
    return Hive.openLazyBox<T>(name);
  }

  // Hive keys must be ASCII, and user names may not be.
  String _prefix(String owner) => '${Uri.encodeComponent(owner)}/';

  Iterable<String> _keysOf(LazyBox<Object?> box, String owner) =>
      box.keys.cast<String>().where((key) => key.startsWith(_prefix(owner)));

  @override
  Future<List<SavedDesign>> load(String owner) async {
    final (pictures, projects) = (await _pictures, await _projects);
    // All at once: browsers take some milliseconds for each answer.
    final designs = await [
      for (final key in {
        ..._keysOf(pictures, owner),
        ..._keysOf(projects, owner),
      })
        _design(owner, key),
    ].wait;
    return designs.nonNulls.toList()
      ..sort((a, b) => a.editedAt.compareTo(b.editedAt));
  }

  Future<SavedDesign?> _design(String owner, String key) async {
    final (image, project, (name, folder)) = await (
      _pictures.then((box) => box.get(key)),
      _project(key),
      _label(key),
    ).wait;
    if (image == null && project == null) return null;
    return SavedDesign(
      id: key.substring(_prefix(owner).length),
      image: image,
      project: project,
      givenName: name,
      folder: folder,
      isUnreadable: project == null && (await _projects).containsKey(key),
    );
  }

  Future<DesignDocument?> _project(String key) async {
    final json = await (await _projects).get(key);
    if (json == null) return null;
    try {
      return DesignDocument.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (error) {
      // Its picture can still be shown.
      debugPrint('Could not read the design $key: $error');
      return null;
    }
  }

  Future<(String? name, String? folder)> _label(String key) async {
    final json = await (await _labels).get(key);
    if (json == null) return (null, null);
    final label = jsonDecode(json) as Map<String, dynamic>;
    return (label['name'] as String?, label['folder'] as String?);
  }

  @override
  Future<void> save(
    String owner,
    SavedDesign design, {
    Map<String, Uint8List> photos = const {},
  }) async {
    final key = '${_prefix(owner)}${design.id}';
    final project = design.project;
    // Photos first: a design must never point to a photo that is missing.
    final photoBox = await _photos;
    for (final MapEntry(key: file, value: bytes) in photos.entries) {
      final photoKey = '${_prefix(owner)}$file';
      if (!photoBox.containsKey(photoKey)) await photoBox.put(photoKey, bytes);
    }
    if (project != null) {
      await (await _projects).put(key, jsonEncode(project.toJson()));
    }
    if (design.image case final image?) {
      await (await _pictures).put(key, image);
    }
    await label(owner, design);
  }

  @override
  Future<void> label(String owner, SavedDesign design) async {
    final box = await _labels;
    final key = '${_prefix(owner)}${design.id}';
    final label = {
      if (design.givenName != null) 'name': design.givenName,
      if (design.folder != null) 'folder': design.folder,
    };
    if (label.isEmpty) {
      await box.delete(key);
    } else {
      await box.put(key, jsonEncode(label));
    }
  }

  @override
  Future<Map<String, Uint8List>> loadPhotos(
    String owner,
    SavedDesign design,
  ) async {
    final box = await _photos;
    final photos = <String, Uint8List>{};
    for (final file in design.project?.imageFiles ?? const <String>{}) {
      final bytes = await box.get('${_prefix(owner)}$file');
      if (bytes == null) throw StateError('The photo $file is missing');
      photos[file] = bytes;
    }
    return photos;
  }

  @override
  Future<void> delete(String owner, String id) async {
    final key = '${_prefix(owner)}$id';
    await (await _pictures).delete(key);
    await (await _projects).delete(key);
    await (await _labels).delete(key);
    await _deleteUnusedPhotos(owner);
  }

  Future<void> _deleteUnusedPhotos(String owner) async {
    final (projects, photos) = (await _projects, await _photos);
    final used = <String>{};
    for (final key in _keysOf(projects, owner)) {
      final project = await _project(key);
      // Not readable by this version, so its photos are not known either.
      if (project == null) return;
      used.addAll(project.imageFiles);
    }
    final prefix = _prefix(owner);
    await photos.deleteAll([
      for (final key in _keysOf(photos, owner))
        if (!used.contains(key.substring(prefix.length))) key,
    ]);
  }

  @override
  Future<List<String>> loadFolders(String owner) async {
    final json = await (await _folders).get(_prefix(owner));
    return json == null ? [] : (jsonDecode(json) as List).cast<String>();
  }

  @override
  Future<void> saveFolders(String owner, List<String> folders) async =>
      (await _folders).put(_prefix(owner), jsonEncode(folders));

  @override
  Future<String?> loadLedger(String owner) async =>
      (await _ledgers).get(_prefix(owner));

  @override
  Future<void> saveLedger(String owner, String ledger) async =>
      (await _ledgers).put(_prefix(owner), ledger);
}
