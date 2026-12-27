import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Draws a circle of thread stitches around the middle of its box.
class StitchedRingPainter extends CustomPainter {
  const StitchedRingPainter({
    required this.color,
    this.radius,
    this.strokeWidth = 2.5,
    this.stitches = 48,
    this.turn = 0,
    this.drawn = 1,
    this.stitchLength = 0.5,
  });

  final Color color;

  /// Half of the shortest side when left out.
  final double? radius;
  final double strokeWidth;
  final int stitches;

  /// How far the ring is rotated, in full turns.
  final double turn;

  /// How much of the ring is sewn, from 0 to 1, clockwise from the top.
  final double drawn;

  /// The part of each step that is thread. At 1 the stitches touch.
  final double stitchLength;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn <= 0) return;
    final circle = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius ?? size.shortestSide / 2,
    );
    final step = 2 * math.pi / stitches;
    final start = turn * 2 * math.pi - math.pi / 2;
    final path = Path();
    for (var i = 0; i < stitches * drawn; i++) {
      final length = math.min(1.0, stitches * drawn - i) * step * stitchLength;
      path.addArc(circle, start + i * step, length);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(StitchedRingPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.stitches != stitches ||
      old.turn != turn ||
      old.drawn != drawn ||
      old.stitchLength != stitchLength;
}
