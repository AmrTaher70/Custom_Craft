import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

enum IntroArtwork { planet, waves }

/// The round example pictures on the AI page of the introduction.
class IntroArtworkPainter extends CustomPainter {
  const IntroArtworkPainter(this.artwork);

  final IntroArtwork artwork;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    canvas
      ..save()
      ..clipPath(Path()..addOval(frame))
      // Both pictures are laid out on a 100 x 100 grid.
      ..scale(size.width / 100, size.height / 100);
    switch (artwork) {
      case IntroArtwork.planet:
        _paintPlanet(canvas);
      case IntroArtwork.waves:
        _paintWaves(canvas);
    }
    canvas.restore();
  }

  void _paintPlanet(Canvas canvas) {
    const sky = Rect.fromLTWH(0, 0, 100, 100);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff2B2A5C), Color(0xffB5446E), AppColors.orange],
        ).createShader(sky),
    );
    final star = Paint()..color = Colors.white;
    for (final (x, y, r) in const [
      (22.0, 24.0, 1.6),
      (76.0, 18.0, 1.2),
      (86.0, 40.0, 1.6),
      (14.0, 50.0, 1.1),
      (46.0, 10.0, 1.1),
    ]) {
      canvas.drawCircle(Offset(x, y), r, star);
    }

    final ring = Paint()
      ..color = const Color(0xffFFE9C9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final ringShape =
        Rect.fromCenter(center: Offset.zero, width: 74, height: 20);
    canvas
      ..save()
      ..translate(50, 46)
      ..rotate(-0.35)
      ..drawArc(ringShape, math.pi, math.pi, false, ring)
      ..drawCircle(Offset.zero, 21, Paint()..color = AppColors.yellow)
      ..drawArc(ringShape, 0, math.pi, false, ring)
      ..restore()
      ..drawPath(
        Path()
          ..moveTo(0, 84)
          ..quadraticBezierTo(28, 66, 54, 82)
          ..quadraticBezierTo(76, 94, 100, 76)
          ..lineTo(100, 100)
          ..lineTo(0, 100)
          ..close(),
        Paint()..color = const Color(0xff2B2A5C),
      );
  }

  void _paintWaves(Canvas canvas) {
    canvas
      ..drawColor(const Color(0xffFFE3B0), BlendMode.src)
      ..drawCircle(const Offset(50, 46), 22, Paint()..color = AppColors.red);
    for (final (i, color) in const [
      Color(0xff8CCBD8),
      Color(0xff4A9DB5),
      Color(0xff1F6078),
    ].indexed) {
      final top = 54.0 + i * 15;
      final wave = Path()..moveTo(-20.0 + i * 12 - 24, top);
      for (var n = 0; n < 7; n++) {
        wave.relativeQuadraticBezierTo(12, n.isEven ? -11 : 11, 24, 0);
      }
      wave
        ..lineTo(140, 110)
        ..lineTo(-60, 110)
        ..close();
      canvas.drawPath(wave, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(IntroArtworkPainter old) => old.artwork != artwork;
}
