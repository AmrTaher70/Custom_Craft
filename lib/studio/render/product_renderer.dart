import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/widgets.dart';

/// Draws a product. The rest of the studio knows nothing about the 3D engine,
/// so the engine can be exchanged by writing another one of these.
abstract interface class ProductRenderer {
  /// Prepares [garment], which replaces the one before it together with the
  /// next print. Throws when this device cannot show 3D.
  Future<void> load(Garment garment);

  /// Shows [print] on the product. The caller may dispose it afterwards. Not
  /// [isFinal] means that a newer one follows soon, so speed matters most.
  Future<void> setPrint(ui.Image print, {required bool isFinal});

  /// [color] is for the parts without a print: the inside and the cords.
  Future<void> setFabric(Fabric fabric, Fabric rib, Color color);

  void setCamera(StudioCamera camera);

  /// A picture of the product as [camera] sees it, on a see-through background.
  Future<ui.Image> capture(StudioCamera camera, Size size);

  Widget build(BuildContext context);
  void dispose();
}
