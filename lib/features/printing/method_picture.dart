import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/models/print_shop.dart';
import 'package:flutter/material.dart';

/// The user's own artwork on cloth, drawn with the look that a way of printing
/// gives. It is an illustration and no proof.
class MethodPicture extends StatelessWidget {
  const MethodPicture({
    super.key,
    required this.method,
    required this.artwork,
    required this.cloth,
    this.isCloth = true,
  });

  final PrintMethod method;
  final ui.Image artwork;
  final Color cloth;

  /// False for hard things, which have no threads.
  final bool isCloth;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: _MethodPainter(method, artwork, cloth, isCloth),
          child: const SizedBox.expand(),
        ),
      );
}

class _MethodPainter extends CustomPainter {
  _MethodPainter(this.method, this.artwork, this.cloth, this.isCloth);

  final PrintMethod method;
  final ui.Image artwork;
  final Color cloth;
  final bool isCloth;

  late final _whole =
      Offset.zero & Size(artwork.width.toDouble(), artwork.height.toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas
      ..clipRect(page)
      ..drawRect(page, Paint()..color = cloth);
    if (isCloth) _weave(canvas, page, 0.07);
    final fitted = applyBoxFit(BoxFit.contain, _whole.size, size * 0.78);
    final at = Alignment.center.inscribe(fitted.destination, page);

    switch (method) {
      case PrintMethod.embroidery:
        _shadow(canvas, at, const Offset(0, 1.6), 1.4, 0.45);
        _inked(canvas, at, (inside) => _stitches(inside, at));
      case PrintMethod.dtf:
        _shadow(canvas, at, const Offset(0, 0.8), 0.8, 0.3);
        _inked(canvas, at, (inside) => _shine(inside, at, 0.17, 0.5));
      case PrintMethod.heat:
        // The edge of the film around the picture.
        for (var i = 0; i < 8; i++) {
          _image(
            canvas,
            at.shift(Offset.fromDirection(i * math.pi / 4, 2.2)),
            Paint()
              ..colorFilter = const ColorFilter.mode(
                Color(0x40FFFFFF),
                BlendMode.srcIn,
              ),
          );
        }
        _inked(canvas, at, (inside) => _shine(inside, at, 0.14, 0.9));
      case PrintMethod.dtg:
        _inked(canvas, at, (inside) => _weave(inside, at, 0.2));
      case PrintMethod.screen:
        _inked(canvas, at, (inside) => _dots(inside, at));
      case PrintMethod.sublimation:
        // Dye mixes with the colour of the cloth.
        _image(canvas, at, Paint()..blendMode = BlendMode.multiply);
        _weave(canvas, at, 0.06);
      case PrintMethod.vinyl:
        _shadow(canvas, at, const Offset(1, 1.5), 0, 0.5);
        _inked(canvas, at, (inside) => _shine(inside, at, 0.28, 0.16));
      case PrintMethod.uv:
        _shadow(canvas, at, const Offset(0.8, 1.4), 0.6, 0.4);
        _image(
          canvas,
          at.shift(const Offset(-0.8, -0.9)),
          Paint()
            ..colorFilter =
                const ColorFilter.mode(Color(0xB0FFFFFF), BlendMode.srcIn),
        );
        _inked(canvas, at, (inside) => _shine(inside, at, 0.3, 0.3));
    }
  }

  void _image(Canvas canvas, Rect at, Paint paint) => canvas.drawImageRect(
        artwork,
        _whole,
        at,
        paint..filterQuality = FilterQuality.medium,
      );

  void _shadow(Canvas canvas, Rect at, Offset by, double blur, double alpha) =>
      _image(
        canvas,
        at.shift(by),
        Paint()
          ..colorFilter = ColorFilter.mode(
            Colors.black.withValues(alpha: alpha),
            BlendMode.srcIn,
          )
          ..imageFilter = blur == 0
              ? null
              : ui.ImageFilter.blur(
                  sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal),
      );

  /// The artwork, with [texture] only where there is ink.
  void _inked(Canvas canvas, Rect at, void Function(Canvas) texture) {
    canvas.saveLayer(at.inflate(2), Paint());
    _image(canvas, at, Paint());
    canvas.saveLayer(at.inflate(2), Paint()..blendMode = BlendMode.srcATop);
    texture(canvas);
    canvas
      ..restore()
      ..restore();
  }

  void _weave(Canvas canvas, Rect on, double alpha) {
    final dark = Paint()
      ..color = Colors.black.withValues(alpha: alpha)
      ..strokeWidth = 0.7;
    final light = Paint()
      ..color = Colors.white.withValues(alpha: alpha)
      ..strokeWidth = 0.7;
    for (var x = on.left; x < on.right; x += 2.6) {
      canvas
        ..drawLine(Offset(x, on.top), Offset(x, on.bottom), dark)
        ..drawLine(Offset(x + 1.2, on.top), Offset(x + 1.2, on.bottom), light);
    }
    for (var y = on.top; y < on.bottom; y += 2.6) {
      canvas.drawLine(Offset(on.left, y), Offset(on.right, y), dark);
    }
  }

  void _stitches(Canvas canvas, Rect on) {
    const length = 7.0;
    const apart = 1.9;
    final dark = Paint()
      ..color = const Color(0x52000000)
      ..strokeWidth = 0.8;
    final light = Paint()
      ..color = const Color(0x5CFFFFFF)
      ..strokeWidth = 0.7;
    var row = 0;
    for (var y = on.top - length; y < on.bottom + length; y += apart, row++) {
      // Rows begin at different places, as a machine sews them.
      for (var x = on.left - (row * 2.7) % length; x < on.right; x += length) {
        final from = Offset(x + 0.6, y);
        final to = Offset(x + length - 0.6, y - 2.4);
        canvas
          ..drawLine(from, to, light)
          ..drawLine(
            from + const Offset(0, 0.9),
            to + const Offset(0, 0.9),
            dark,
          );
      }
    }
  }

  void _dots(Canvas canvas, Rect on) {
    final dots = <Offset>[];
    var row = 0;
    for (var y = on.top; y < on.bottom; y += 2.6, row++) {
      for (var x = on.left + (row.isOdd ? 1.6 : 0); x < on.right; x += 3.2) {
        dots.add(Offset(x, y));
      }
    }
    canvas.drawPoints(
      ui.PointMode.points,
      dots,
      Paint()
        ..color = const Color(0x3DFFFFFF)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Light that falls across a smooth film.
  void _shine(Canvas canvas, Rect on, double alpha, double width) =>
      canvas.drawRect(
        on,
        Paint()
          ..shader = ui.Gradient.linear(
            on.topLeft,
            on.bottomRight,
            [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: alpha),
              Colors.white.withValues(alpha: 0),
            ],
            [
              0.42 - width / 2 < 0 ? 0 : 0.42 - width / 2,
              0.42,
              math.min(1, 0.42 + width / 2)
            ],
          ),
      );

  @override
  bool shouldRepaint(_MethodPainter old) =>
      old.method != method || old.artwork != artwork || old.cloth != cloth;
}
