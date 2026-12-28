import 'dart:async';
import 'dart:ui' as ui;

import 'package:custom_craft/core/config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:http/http.dart' as http;

/// The files that the catalog names: models, pictures and cloth.
///
/// Most come with the app. The rest is downloaded from the same folder as the
/// catalog on the server, and kept on the device. A file never changes: when
/// its content does, it gets a new name.
class CatalogFiles {
  CatalogFiles({
    String server = AppConfig.catalogUrl,
    http.Client? client,
    this.folder,
  })  : _server = Uri.parse(server),
        _givenClient = client;

  /// Tests put their own here.
  static CatalogFiles shared = CatalogFiles();

  static const _timeout = Duration(seconds: 30);

  /// No file of the catalog comes near this.
  static const _largest = 8 * 1024 * 1024;

  /// Where downloads are kept, for tests. Without it Hive finds the app's own
  /// folder.
  final String? folder;
  final Uri _server;
  final http.Client? _givenClient;
  late final _client = _givenClient ?? http.Client();

  /// What comes from a server becomes part of the app, so it has to be one
  /// that nobody can listen in on or stand in for.
  bool get hasServer => _server.isScheme('https');

  late final Future<Set<String>> _own = () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest.listAssets().toSet();
  }();

  late final Future<LazyBox<Uint8List>> _saved = () async {
    folder == null ? await Hive.initFlutter() : Hive.init(folder);
    return Hive.openLazyBox<Uint8List>('catalog');
  }();

  final Map<String, Future<Uint8List>> _downloads = {};

  Future<Uint8List> loadOwn(String path) async =>
      Uint8List.sublistView(await rootBundle.load(path));

  /// Null when there is no copy on the device.
  Future<Uint8List?> loadSaved(String path) async {
    try {
      return await (await _saved).get(path);
    } catch (error) {
      debugPrint('Could not read $path: $error');
      return null;
    }
  }

  Future<void> save(String path, Uint8List bytes) async {
    try {
      await (await _saved).put(path, bytes);
    } catch (error) {
      // The device may be full. It is downloaded again the next time.
      debugPrint('Could not keep $path: $error');
    }
  }

  Future<Uint8List> download(String path) async {
    // Paths come from the server too. They may not lead anywhere else.
    if (!RegExp(r'^assets/[\w/.-]+$').hasMatch(path) || path.contains('..')) {
      throw FormatException('Not a file of the catalog: $path');
    }
    final answer = await _client.get(_server.resolve(path)).timeout(_timeout);
    if (answer.statusCode != 200) {
      throw StateError('$path: status ${answer.statusCode}');
    }
    if (answer.bodyBytes.length > _largest) {
      throw StateError('$path is too big');
    }
    return answer.bodyBytes;
  }

  /// The file at [path], from wherever it is.
  Future<Uint8List> load(String path) async {
    if (!hasServer || (await _own).contains(path)) return loadOwn(path);
    return _downloads[path] ??= () async {
      try {
        if (await loadSaved(path) case final saved?) return saved;
        final bytes = await download(path);
        unawaited(save(path, bytes));
        return bytes;
      } finally {
        // It is on the device now, or worth another try.
        unawaited(_downloads.remove(path));
      }
    }();
  }

  Future<ui.Image> loadImage(String path) async {
    final codec = await ui.instantiateImageCodec(await load(path));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  }

  /// A picture of the catalog, for widgets.
  ImageProvider picture(String path) {
    if (hasServer) return _CatalogPicture(this, path);
    return AssetImage(path);
  }
}

class _CatalogPicture extends ImageProvider<_CatalogPicture> {
  const _CatalogPicture(this.files, this.path);

  final CatalogFiles files;
  final String path;

  @override
  Future<_CatalogPicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _CatalogPicture key,
    ImageDecoderCallback decode,
  ) =>
      MultiFrameImageStreamCompleter(
        codec: files
            .load(path)
            .then(ui.ImmutableBuffer.fromUint8List)
            .then(decode),
        scale: 1,
        debugLabel: path,
      );

  @override
  bool operator ==(Object other) =>
      other is _CatalogPicture && other.files == files && other.path == path;

  @override
  int get hashCode => Object.hash(files, path);
}
