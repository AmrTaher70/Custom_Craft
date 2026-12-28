import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/library/shapes.dart';
import 'package:custom_craft/studio/model/effects.dart';
import 'package:custom_craft/studio/surface/photo_colors.dart';
import 'package:flutter/widgets.dart';

/// The size of a picture of [source] pixels after [effects], in those same
/// pixels. Borders and shadows are not counted: they lie around it.
Size sizeAfter(Effects effects, Size source) {
  final tile = _tileSize(effects, source);
  final repeat = effects.repeat;
  return repeat == null
      ? tile
      : Size(
          tile.width * _across(repeat),
          tile.height * repeat.rows +
              tile.width * repeat.gap * (repeat.rows - 1),
        );
}

double _across(Repeat repeat) =>
    repeat.columns +
    repeat.gap * (repeat.columns - 1) +
    (_isShifted(repeat) ? (1 + repeat.gap) / 2 : 0);

bool _isShifted(Repeat repeat) => repeat.isShifted && repeat.rows > 1;

Size _tileSize(Effects effects, Size source) {
  final size = Size(
    source.width * effects.crop.width,
    source.height * effects.crop.height,
  );
  return effects.mask.isSquare ? Size.square(size.shortestSide) : size;
}

/// The room around the picture for its border and its shadow.
double _marginOf(Effects effects, Size tile) {
  final (border, shadow) = (effects.border, effects.shadow);
  return tile.shortestSide *
      ((border?.width ?? 0) +
          (shadow == null ? 0 : shadow.distance + shadow.blur * 2));
}

/// Draws [source] with [effects]. Returns the picture, which has its middle at
/// the middle of the content, and its width divided by the content's width.
Future<(ui.Image, double)> applyEffects(
  Effects effects,
  ui.Image source, {
  required double longestSide,
}) async {
  final original = Size(source.width.toDouble(), source.height.toDouble());
  final tile = _tileSize(effects, original);
  final whole = sizeAfter(effects, original);
  final margin = _marginOf(effects, tile);
  final scale = math.min(1.0, longestSide / (whole.longestSide + margin * 2));

  // One tile at its final size.
  final edge = (margin * scale).ceilToDouble();
  final size = tile * scale;
  final (width, height) = (
    (size.width + edge * 2).ceil(),
    (size.height + edge * 2).ceil(),
  );
  var picture = await record(width, height, (canvas) {
    canvas.translate(edge, edge);
    _paintBody(canvas, effects, source, original, size);
  });
  if (effects.border case final border? when border.width > 0) {
    final outline = await _grown(
      picture,
      border.width * size.shortestSide,
      border.color,
    );
    picture = await _replace(picture, (canvas, body) {
      canvas
        ..drawImage(outline, Offset.zero, Paint())
        ..drawImage(body, Offset.zero, Paint());
    });
    outline.dispose();
  }
  if (effects.shadow case final shadow?) {
    picture = await _replace(picture, (canvas, body) {
      final by = shadow.distance * size.shortestSide * math.sqrt1_2;
      final blur = shadow.blur * size.shortestSide;
      final paint = _silhouette(shadow.color.withValues(alpha: 0.6));
      if (blur > 0) {
        paint.imageFilter = ui.ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: TileMode.decal,
        );
      }
      canvas
        ..drawImage(body, Offset(by, by), paint)
        ..drawImage(body, Offset.zero, Paint());
    });
  }

  final repeat = effects.repeat;
  if (repeat == null) return (picture, width / size.width);
  final all = whole * scale;
  final step = size.width * (1 + repeat.gap);
  final sheet = await record(
    (all.width + edge * 2).ceil(),
    (all.height + edge * 2).ceil(),
    (canvas) {
      for (var row = 0; row < repeat.rows; row++) {
        final shift = row.isOdd && _isShifted(repeat) ? step / 2 : 0;
        for (var column = 0; column < repeat.columns; column++) {
          canvas.drawImage(
            picture,
            Offset(
              column * step + shift,
              row * (size.height + size.width * repeat.gap),
            ),
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
      }
    },
  );
  picture.dispose();
  return (sheet, sheet.width / all.width);
}

void _paintBody(
  Canvas canvas,
  Effects effects,
  ui.Image source,
  Size original,
  Size size,
) {
  final area = Offset.zero & size;
  if (effects.mask != MaskShape.none) {
    canvas.clipPath(maskPath(effects.mask, size));
  }
  final gradient = effects.gradient;
  if (gradient != null) canvas.saveLayer(area, Paint());

  final crop = Rect.fromLTRB(
    effects.crop.left * original.width,
    effects.crop.top * original.height,
    effects.crop.right * original.width,
    effects.crop.bottom * original.height,
  );
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (photoColors(effects) case final colors?) {
    paint.colorFilter = ColorFilter.matrix(colors);
  }
  canvas
    ..save()
    ..translate(size.width / 2, size.height / 2)
    ..scale(effects.flipX ? -1 : 1, effects.flipY ? -1 : 1)
    ..translate(-size.width / 2, -size.height / 2)
    ..drawImageRect(
      source,
      effects.mask.isSquare
          ? Rect.fromCenter(
              center: crop.center,
              width: crop.shortestSide,
              height: crop.shortestSide,
            )
          : crop,
      area,
      paint,
    )
    ..restore();

  if (gradient != null) {
    canvas
      ..drawRect(
        area,
        Paint()
          ..blendMode = BlendMode.srcIn
          ..shader = gradientOf(gradient).createShader(area),
      )
      ..restore();
  }
}

LinearGradient gradientOf(TwoColors colors) {
  final direction = Offset.fromDirection(colors.angle * math.pi / 180);
  return LinearGradient(
    begin: Alignment(-direction.dx, -direction.dy),
    end: Alignment(direction.dx, direction.dy),
    colors: [colors.from, colors.to],
  );
}

Path maskPath(MaskShape mask, Size size) {
  final corner = Radius.circular(size.shortestSide * 0.16);
  Path fitted(Path path) => path.transform(
        Matrix4.diagonal3Values(size.width, size.height, 1).storage,
      );
  return switch (mask) {
    MaskShape.none => Path()..addRect(Offset.zero & size),
    MaskShape.rounded => Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, corner)),
    MaskShape.arch => Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: Radius.circular(size.width / 2),
          topRight: Radius.circular(size.width / 2),
        ),
      ),
    MaskShape.circle => fitted(circlePath()),
    MaskShape.blob => fitted(blobPath()),
    MaskShape.heart => fitted(heartPath()),
    MaskShape.star => fitted(starPath(5, 0.5)),
    MaskShape.hexagon => fitted(polygonPath(6)),
  };
}

/// The outline of [image], [reach] pixels larger on all sides, in [color].
Future<ui.Image> _grown(ui.Image image, double reach, Color color) async {
  // Copies around a circle leave notches at sharp tips, unless the tips are
  // round already. So this starts small, and each step can be larger.
  var grown = image;
  for (final (share, steps) in [(0.1, 16), (0.25, 24), (0.65, 40)]) {
    final before = grown;
    grown = await record(image.width, image.height, (canvas) {
      final paint = _silhouette(color);
      canvas.drawImage(before, Offset.zero, paint);
      for (var i = 0; i < steps; i++) {
        canvas.drawImage(
          before,
          Offset.fromDirection(i * 2 * math.pi / steps, reach * share),
          paint,
        );
      }
    });
    if (before != image) before.dispose();
  }
  return grown;
}

Paint _silhouette(Color color) =>
    Paint()..colorFilter = ColorFilter.mode(color, BlendMode.srcIn);

Future<ui.Image> _replace(
  ui.Image old,
  void Function(Canvas canvas, ui.Image old) draw,
) async {
  final image =
      await record(old.width, old.height, (canvas) => draw(canvas, old));
  old.dispose();
  return image;
}

Future<ui.Image> record(
  int width,
  int height,
  void Function(Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(math.max(1, width), math.max(1, height));
  picture.dispose();
  return image;
}
