import 'dart:typed_data';

import 'package:hive_flutter/hive_flutter.dart';

class SavedDesign {
  const SavedDesign({required this.id, required this.image});

  final String id;
  final Uint8List image;
}

abstract interface class DesignStorage {
  Future<List<SavedDesign>> load(String owner);
  Future<void> save(String owner, SavedDesign design);
  Future<void> delete(String owner, String id);
}

/// Keeps designs on the device: IndexedDB in browsers, files elsewhere.
class HiveDesignStorage implements DesignStorage {
  late final Future<LazyBox<Uint8List>> _box = _open();

  Future<LazyBox<Uint8List>> _open() async {
    await Hive.initFlutter();
    return Hive.openLazyBox<Uint8List>('designs');
  }

  // Hive keys must be ASCII, and user names may not be.
  String _prefix(String owner) => '${Uri.encodeComponent(owner)}/';

  @override
  Future<List<SavedDesign>> load(String owner) async {
    final box = await _box;
    final prefix = _prefix(owner);
    final keys = box.keys.cast<String>().where((key) => key.startsWith(prefix));
    final designs = <SavedDesign>[];
    for (final key in keys.toList()..sort()) {
      final image = await box.get(key);
      if (image != null) {
        designs.add(
          SavedDesign(id: key.substring(prefix.length), image: image),
        );
      }
    }
    return designs;
  }

  @override
  Future<void> save(String owner, SavedDesign design) async =>
      (await _box).put('${_prefix(owner)}${design.id}', design.image);

  @override
  Future<void> delete(String owner, String id) async =>
      (await _box).delete('${_prefix(owner)}$id');
}
