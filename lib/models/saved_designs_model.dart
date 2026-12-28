import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/foundation.dart';

/// The designs of whoever is using the app, and the folders they are in.
class SavedDesignsModel extends ChangeNotifier {
  SavedDesignsModel(this._storage);

  static const _guest = 'guest';

  final DesignStorage _storage;
  String? _owner;
  bool _isLoading = false;
  List<SavedDesign> _designs = [];
  List<String> _folders = [];

  /// Photos of designs saved since the app opened, stored or not.
  final Map<String, Map<String, Uint8List>> _photos = {};

  bool get isLoading => _isLoading;

  /// The one that was edited last comes last.
  List<SavedDesign> get designs => List.unmodifiable(_designs);

  /// By name.
  List<String> get folders => List.unmodifiable(_folders);

  SavedDesign? design(String id) =>
      _designs.where((design) => design.id == id).firstOrNull;

  /// Shows the designs of [userName], or of the guest when it is null.
  Future<void> showDesignsOf(String? userName) async {
    final owner = userName == null ? _guest : 'user:$userName';
    if (owner == _owner) return;
    _owner = owner;
    _designs = [];
    _folders = [];
    _photos.clear();
    _isLoading = true;

    List<SavedDesign> stored = [];
    List<String> folders = [];
    try {
      stored = await _storage.load(owner);
      folders = await _storage.loadFolders(owner);
    } catch (error) {
      debugPrint('Could not load designs: $error');
    }
    // The user may have changed while the designs were loading.
    if (owner != _owner) return;
    _designs = [...stored, ..._designs];
    _setFolders({
      ...folders,
      ..._folders,
      // A folder must not be lost while there are designs in it.
      for (final design in stored)
        if (design.folder != null) design.folder!,
    });
    _isLoading = false;
    notifyListeners();
  }

  void _setFolders(Iterable<String> folders) => _folders = folders.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  /// Adds a design, or replaces the one that was saved from the same [project].
  /// Without an [image] it keeps the one that it had.
  ///
  /// Returns false if the design could not be stored on the device. It is still
  /// shown until the app closes.
  Future<bool> add(
    Uint8List? image, {
    DesignDocument? project,
    Map<String, Uint8List> photos = const {},
  }) {
    final id = project?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    final before = design(id) ?? SavedDesign(id: id);
    return _put(before.copyWith(image: image, project: project), photos);
  }

  Future<bool> _put(SavedDesign design, Map<String, Uint8List> photos) async {
    _designs = [..._designs.where((other) => other.id != design.id), design];
    if (design.project != null) _photos[design.id] = photos;
    notifyListeners();
    return _try(() => _storage.save(_owner ?? _guest, design, photos: photos));
  }

  Future<bool> _try(Future<void> Function() store) async {
    try {
      await store();
      return true;
    } catch (error) {
      debugPrint('Could not store the design: $error');
      return false;
    }
  }

  /// The photos in [design], needed to edit it again.
  Future<Map<String, Uint8List>> photosOf(SavedDesign design) async =>
      _photos[design.id] ?? await _storage.loadPhotos(_owner ?? _guest, design);

  Future<void> remove(SavedDesign design) async {
    _designs = _designs.where((other) => other.id != design.id).toList();
    _photos.remove(design.id);
    notifyListeners();
    await _storage.delete(_owner ?? _guest, design.id);
  }

  /// Makes a copy that can be changed on its own.
  Future<bool> duplicate(SavedDesign design) async {
    final now = DateTime.now();
    final id = now.microsecondsSinceEpoch.toString();
    final Map<String, Uint8List> photos;
    try {
      photos = design.project == null ? const {} : await photosOf(design);
    } catch (error) {
      debugPrint('Could not copy the design: $error');
      return false;
    }
    return _put(
      design.copyWith(
        id: id,
        project: design.project?.copyWith(
          id: id,
          createdAt: now,
          updatedAt: now,
        ),
        givenName: _nameOfCopy(design.name),
      ),
      photos,
    );
  }

  /// "Beach" becomes "Beach copy", and after that "Beach copy 2".
  String _nameOfCopy(String name) {
    final base = name.replaceFirst(RegExp(r' copy( \d+)?$'), '');
    final taken = {for (final design in _designs) design.name};
    var copy = '$base copy';
    for (var i = 2; taken.contains(copy); i++) {
      copy = '$base copy $i';
    }
    return copy;
  }

  Future<bool> rename(SavedDesign design, String name) =>
      _label(design.copyWith(givenName: name));

  /// Puts [design] in [folder], or in none.
  Future<bool> move(SavedDesign design, String? folder) =>
      _label(design.copyWith(folder: () => folder));

  /// Changes the name or folder of a design. It keeps its place in the list,
  /// because the design itself was not edited.
  Future<bool> _label(SavedDesign design) {
    _designs = [
      for (final other in _designs) other.id == design.id ? design : other,
    ];
    notifyListeners();
    return _try(() => _storage.label(_owner ?? _guest, design));
  }

  Future<bool> addFolder(String name) => _storeFolders({..._folders, name});

  /// If there is already a folder called [name], they become one.
  Future<bool> renameFolder(String folder, String name) async {
    if (name == folder) return true;
    final isStored = await _storeFolders({
      for (final other in _folders)
        if (other != folder) other,
      name,
    });
    return await _moveAll(folder, name) && isStored;
  }

  /// The designs in [folder] stay, outside of it.
  Future<bool> removeFolder(String folder) async {
    // The designs first: they would bring the folder back.
    final isMoved = await _moveAll(folder, null);
    return await _storeFolders(_folders.where((f) => f != folder)) && isMoved;
  }

  Future<bool> _moveAll(String from, String? to) async {
    var isStored = true;
    for (final design in _designs.where((d) => d.folder == from).toList()) {
      isStored = await move(design, to) && isStored;
    }
    return isStored;
  }

  Future<bool> _storeFolders(Iterable<String> folders) {
    _setFolders(folders);
    notifyListeners();
    return _try(() => _storage.saveFolders(_owner ?? _guest, _folders));
  }
}
