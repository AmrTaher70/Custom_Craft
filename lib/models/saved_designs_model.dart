import 'package:custom_craft/services/design_storage.dart';
import 'package:flutter/foundation.dart';

/// The finished designs of whoever is using the app.
class SavedDesignsModel extends ChangeNotifier {
  SavedDesignsModel(this._storage);

  static const _guest = 'guest';

  final DesignStorage _storage;
  String? _owner;
  bool _isLoading = false;
  List<SavedDesign> _designs = [];

  bool get isLoading => _isLoading;
  List<SavedDesign> get designs => List.unmodifiable(_designs);

  /// Shows the designs of [userName], or of the guest when it is null.
  Future<void> showDesignsOf(String? userName) async {
    final owner = userName == null ? _guest : 'user:$userName';
    if (owner == _owner) return;
    _owner = owner;
    _designs = [];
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

  /// Returns false if the design could not be stored on the device. It is still
  /// shown until the app closes.
  Future<bool> add(Uint8List image) async {
    final design = SavedDesign(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      image: image,
    );
    _designs = [..._designs, design];
    notifyListeners();
    try {
      await _storage.save(_owner ?? _guest, design);
      return true;
    } catch (error) {
      debugPrint('Could not store the design: $error');
      return false;
    }
  }

  Future<void> remove(SavedDesign design) async {
    _designs = _designs.where((other) => other.id != design.id).toList();
    notifyListeners();
    await _storage.delete(_owner ?? _guest, design.id);
  }
}
