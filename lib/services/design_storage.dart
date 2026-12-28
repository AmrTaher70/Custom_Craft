import 'dart:convert';

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

class SavedDesign {
  const SavedDesign({required this.id, required this.image, this.project});

  final String id;
  final Uint8List image;

  /// The design itself, to continue editing. Null for designs that were saved
  /// as a picture only.
  final DesignDocument? project;

  /// The ids of designs without a project are the time they were made.
  DateTime get editedAt =>
      project?.updatedAt ??
      DateTime.fromMicrosecondsSinceEpoch(int.tryParse(id) ?? 0);
}

abstract interface class DesignStorage {
  Future<List<SavedDesign>> load(String owner);

  /// Replaces an earlier design with the same id. [photos] are the photos in
  /// the design's project.
  Future<void> save(
    String owner,
    SavedDesign design, {
    Map<String, Uint8List> photos = const {},
  });

  /// The photos of the design's project.
  Future<Map<String, Uint8List>> loadPhotos(String owner, SavedDesign design);

  Future<void> delete(String owner, String id);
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
    final box = await _pictures;
    final prefix = _prefix(owner);
    final designs = <SavedDesign>[];
    for (final key in _keysOf(box, owner).toList()) {
      final image = await box.get(key);
      if (image != null) {
        designs.add(
          SavedDesign(
            id: key.substring(prefix.length),
            image: image,
            project: await _project(key),
          ),
        );
      }
    }
    return designs..sort((a, b) => a.editedAt.compareTo(b.editedAt));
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
    await (await _pictures).put(key, design.image);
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
}
