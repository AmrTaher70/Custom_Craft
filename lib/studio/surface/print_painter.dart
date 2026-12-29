import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show PointMode;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/alignment.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/material.dart';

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
    bool hasGrid = false,
  }) async {
    final elements = [
      for (final element in design.elements)
        if (element.visible) (element, await pictures.pictureOf(element)),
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
    if (hasGrid) _paintGrid(canvas, size.toDouble(), design.color);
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

  /// In metres. Small products are sewn with finer seams than a shirt.
  late final double _seamWidth =
      0.0022 * math.min(1, garment.min.distanceTo(garment.max) / 0.9);

  /// A thin shadow where pieces are sewn together.
  void _paintSeams(Canvas canvas, double size) {
    // A phone cover is cast in one piece.
    if (garment.seamPartner.every((edge) => edge < 0)) return;
    canvas
      ..save()
      ..scale(size)
      ..drawRawPoints(
        PointMode.lines,
        _seams,
        Paint()
          ..color = const Color(0x40000000)
          ..strokeWidth = _seamWidth / garment.textureMetres
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
  }

  /// Helps to place things. It is never part of a saved picture.
  void _paintGrid(Canvas canvas, double size, Color cloth) {
    final color = cloth.computeLuminance() > 0.35 ? Colors.black : Colors.white;
    canvas
      ..save()
      ..scale(size);
    for (final (lines, opacity, width) in [
      (_grid.$1, 0.22, 0.0011),
      (_grid.$2, 0.55, 0.0018),
    ]) {
      canvas.drawRawPoints(
        PointMode.lines,
        lines,
        Paint()
          ..color = color.withValues(alpha: opacity)
          ..strokeWidth = width / garment.textureMetres,
      );
    }
    canvas.restore();
  }

  /// All lines, and the one through the middle of the front and the back.
  late final (Float32List, Float32List) _grid = () {
    final (lines, middle) = (<double>[], <double>[]);
    for (final part in garment.printableParts) {
      for (final axis in [0, 1, 2]) {
        final along = [
          for (var i = axis; i < part.positions.length; i += 3)
            part.positions[i],
        ];
        const step = Snapping.gridStep;
        final last = (along.reduce(math.max) / step).floor();
        for (var k = (along.reduce(math.min) / step).ceil(); k <= last; k++) {
          cutPart(part, axis, k * step, (triangle, ends) {
            if (!_showsAxis(part, triangle, axis)) return;
            for (final (a, b, share) in ends) {
              for (final j in [0, 1]) {
                final uv = part.texCoords!;
                (axis == 0 && k == 0 ? middle : lines).add(
                  uv[a * 2 + j] + (uv[b * 2 + j] - uv[a * 2 + j]) * share,
                );
              }
            }
          });
        }
      }
    }
    return (Float32List.fromList(lines), Float32List.fromList(middle));
  }();

  /// Lines across run over x on the front and the back, and over z on the
  /// sides.
  static bool _showsAxis(GarmentPart part, int triangle, int axis) {
    if (axis == 1) return true;
    var (x, z) = (0.0, 0.0);
    for (var k = 0; k < 3; k++) {
      final vertex = part.indices[triangle * 3 + k] * 3;
      x += part.normals[vertex];
      z += part.normals[vertex + 2];
    }
    return (z.abs() > x.abs()) == (axis == 0);
  }

  void _paint(
    Canvas canvas,
    DesignElement element,
    PrintPicture picture,
    double size,
    Color cloth,
    ui.Image ink,
    double inkMetres,
  ) {
    final (width, height) =
        (picture.image.width.toDouble(), picture.image.height.toDouble());
    final metres = element.width * picture.spread;
    final patch = ClothMap(
      garment,
      element.anchor,
      metres,
      metres * height / width,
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
          picture.image,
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
