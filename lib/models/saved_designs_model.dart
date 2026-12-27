import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/foundation.dart';

/// The finished designs of whoever is using the app.
class SavedDesignsModel extends ChangeNotifier {
  SavedDesignsModel(this._storage);

  static const _guest = 'guest';

  final DesignStorage _storage;
  String? _owner;
  bool _isLoading = false;
  List<SavedDesign> _designs = [];

  /// Photos of designs saved since the app opened, stored or not.
  final Map<String, Map<String, Uint8List>> _photos = {};

  bool get isLoading => _isLoading;
  List<SavedDesign> get designs => List.unmodifiable(_designs);

  /// Shows the designs of [userName], or of the guest when it is null.
  Future<void> showDesignsOf(String? userName) async {
    final owner = userName == null ? _guest : 'user:$userName';
    if (owner == _owner) return;
    _owner = owner;
    _designs = [];
    _photos.clear();
    _isLoading = true;

    List<SavedDesign> stored = [];
    try {
      stored = await _storage.load(owner);
    } catch (error) {
      debugPrint('Could not load designs: $error');
    }
    // The user may have changed while the designs were loading.
    if (owner != _owner) return;
    _designs = [...stored, ..._designs];
    _isLoading = false;
    notifyListeners();
  }

  /// Adds a design, or replaces the one that was saved from the same [project].
  ///
  /// Returns false if the design could not be stored on the device. It is still
  /// shown until the app closes.
  Future<bool> add(
    Uint8List image, {
    DesignDocument? project,
    Map<String, Uint8List> photos = const {},
  }) async {
    final design = SavedDesign(
      id: project?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      image: image,
      project: project,
    );
    _designs = [..._designs.where((other) => other.id != design.id), design];
    if (project != null) _photos[design.id] = photos;
    notifyListeners();
    try {
      await _storage.save(_owner ?? _guest, design, photos: photos);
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
}
