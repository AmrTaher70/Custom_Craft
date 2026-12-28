import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show PointMode;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/widgets.dart';

/// Paints a whole design into the one texture that covers the product.
class PrintPainter {
  PrintPainter(this.garment, this.pictures);

  final Garment garment;
  final ElementPictures pictures;

  /// Pattern pieces are padded by this many pixels.
  static const _bleedPixels = 8.0;

  /// [ink] is the fabric's print map. One tile of it covers [inkMetres].
  Future<ui.Image> paint(
    DesignDocument design, {
    required int size,
    required ui.Image ink,
    required double inkMetres,
  }) async {
    final elements = [
      for (final element in design.elements)
        if (element.visible)
          (element, await pictures.pictureOf(element.content)),
    ];
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawColor(design.color, BlendMode.src);
    _paintSeams(canvas, size.toDouble());
    for (final (element, picture) in elements) {
      _paint(
        canvas,
        element,
        picture,
        size.toDouble(),
        design.color,
        ink,
        inkMetres,
      );
    }
    final recording = recorder.endRecording();
    final image = await recording.toImage(size, size);
    recording.dispose();
    return image;
  }

  late final _seams = Float32List.fromList([
    for (final (part, outline) in garment.outlines.indexed)
      for (final edge in outline)
        for (final corner in [edge, Garment.nextCorner(edge)])
          for (final k in [0, 1])
            garment.printableParts[part]
                .texCoords![garment.vertexOf(corner) * 2 + k],
  ]);

  /// A thin shadow where pieces are sewn together.
  void _paintSeams(Canvas canvas, double size) {
    canvas
      ..save()
      ..scale(size)
      ..drawRawPoints(
        PointMode.lines,
        _seams,
        Paint()
          ..color = const Color(0x40000000)
          ..strokeWidth = 0.0022 / garment.textureMetres
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
  }

  void _paint(
    Canvas canvas,
    DesignElement element,
    ui.Image picture,
    double size,
    Color cloth,
    ui.Image ink,
    double inkMetres,
  ) {
    final (width, height) =
        (picture.width.toDouble(), picture.height.toDouble());
    final patch = ClothMap(
      garment,
      element.anchor,
      element.width,
      element.width * height / width,
    ).patch(bleed: _bleedPixels / size);
    if (patch.isEmpty) return;
    final targets = Float32List.fromList([
      for (final value in patch.targets) value * size,
    ]);
    final sources = Float32List(patch.sources.length);
    for (var i = 0; i < sources.length; i += 2) {
      sources[i] = patch.sources[i] * width;
      sources[i + 1] = patch.sources[i + 1] * height;
    }
    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      targets,
      textureCoordinates: sources,
    );
    final soaked = element.print == PrintLook.fabric;
    final layered = soaked || element.opacity < 1;
    final sheet = Rect.fromLTWH(0, 0, size, size);
    if (layered) {
      canvas.saveLayer(
        sheet,
        Paint()..color = Color.fromRGBO(0, 0, 0, element.opacity),
      );
    }
    canvas.drawVertices(
      vertices,
      BlendMode.srcOver,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..shader = ui.ImageShader(
          picture,
          TileMode.decal,
          TileMode.decal,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        ),
    );
    if (soaked) {
      // Where the cloth takes less ink, its own colour shows. Prints further
      // down stay covered.
      final tile = inkMetres / garment.textureMetres * size / ink.width;
      canvas.drawRect(
        sheet,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..colorFilter = ColorFilter.matrix([
            0, 0, 0, 0, cloth.r * 255, //
            0, 0, 0, 0, cloth.g * 255, //
            0, 0, 0, 0, cloth.b * 255, //
            0, 0, 0, -1, 255, //
          ])
          ..shader = ui.ImageShader(
            ink,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.diagonal3Values(tile, tile, 1).storage,
            filterQuality: FilterQuality.medium,
          ),
      );
    }
    if (layered) canvas.restore();
    vertices.dispose();
  }
}
