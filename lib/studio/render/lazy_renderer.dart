import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/scene_renderer.dart'
    deferred as engine;
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/widgets.dart';

/// A [ProductRenderer] whose 3D engine is not part of the first download of the
/// web app. Browsers fetch it when a product opens, or before with [prefetch].
class LazyRenderer implements ProductRenderer {
  ProductRenderer? _renderer;
  bool _isDisposed = false;

  /// Fetches what every product needs, so that the first one opens faster.
  static Future<void> prefetch() async {
    try {
      final catalog = await Catalog.shared();
      await catalog.garment(catalog.products.first.styles.first);
      await engine.loadLibrary();
      await engine.loadEngine();
    } catch (error) {
      // Opening a product tries again, and tells people when it fails.
      debugPrint('Could not prepare the 3D engine: $error');
    }
  }

  @override
  Future<void> load(Garment garment) async {
    await engine.loadLibrary();
    if (_isDisposed) return;
    await (_renderer ??= engine.SceneRenderer()).load(garment);
  }

  @override
  Future<void> setPrint(ui.Image print, {required bool isFinal}) async =>
      _renderer?.setPrint(print, isFinal: isFinal);

  @override
  Future<void> setFabric(Fabric fabric, Fabric rib, Color color) async =>
      _renderer?.setFabric(fabric, rib, color);

  @override
  void setCamera(StudioCamera camera) => _renderer?.setCamera(camera);

  @override
  Future<ui.Image> capture(StudioCamera camera, Size size) =>
      _renderer!.capture(camera, size);

  @override
  Widget build(BuildContext context) =>
      _renderer?.build(context) ?? const SizedBox();

  @override
  void dispose() {
    _isDisposed = true;
    _renderer?.dispose();
  }
}
