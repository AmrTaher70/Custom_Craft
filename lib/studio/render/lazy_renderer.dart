import 'dart:async';
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/catalog/catalog_files.dart';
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

  static Future<void>? _prefetching;

  /// Gets ready what every product needs, so that they open at once.
  static Future<void> prefetch() => _prefetching ??= _prefetch();

  static Future<void> _prefetch() async {
    try {
      final catalog = await Catalog.shared();
      final first = [
        for (final product in catalog.in3D) product.styles.first,
      ];
      final fabrics = {
        for (final product in catalog.in3D) product.fabrics.first,
        catalog.rib,
      };
      // What a product page shows before its model is there.
      for (final style in first) {
        unawaited(CatalogFiles.shared.load(style.entrancePicture));
      }
      // All downloads run side by side.
      final (garment, _, _) = await (
        catalog.garment(first.first),
        engine.loadLibrary(),
        Future.wait(fabrics.map(catalog.ink)),
      ).wait;
      await engine.warmUpEngine(garment, [...fabrics]);
      for (final product in catalog.in3D) {
        for (final style in product.styles) {
          await CatalogFiles.shared.load(style.picture);
          await CatalogFiles.shared.load(style.entrancePicture);
        }
        await catalog.garment(product.styles.first);
      }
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
