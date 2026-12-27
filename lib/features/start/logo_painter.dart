import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Draws the Custom Craft logo line by line, so that it can be animated and
/// stays sharp at any size.
class LogoPainter extends CustomPainter {
  const LogoPainter({
    required this.color,
    required this.lines,
    required this.ring,
  });

  /// The logo is laid out on a 72 x 55 grid.
  static const grid = Size(72, 55);
  static const ringRadius = 25.4;
  static const strokeWidth = 3.0;

  static const _center = Offset(36, 27.5);
  static const _innerRadius = 12.8;
  static const _barRadius = 6.3;

  final Color color;

  /// How much of the bars and the inner circle is drawn, from 0 to 1.
  final double lines;

  /// The outer circle: null hides it, 0 is a full circle, and 1 leaves the two
  /// openings where the bars run through.
  final double? ring;

  static final Path _innerCircle = Path()
    ..addArc(
      Rect.fromCircle(center: _center, radius: _innerRadius),
      -math.pi / 2,
      2 * math.pi,
    );

  /// The top bar. The bottom one is the same, turned half way round.
  static final Path _bar = _buildBar();

  static Path _buildBar() {
    const left = Offset(8.8, 8.4);
    const right = Offset(64, 8.4);
    const top = 8.4 - _barRadius;
    const bottom = 8.4 + _barRadius;
    final ringEdge = _center.dx +
        math.sqrt(ringRadius * ringRadius - _innerRadius * _innerRadius);
    return Path()
      ..moveTo(_center.dx, bottom)
      ..lineTo(left.dx, bottom)
      ..arcTo(
        Rect.fromCircle(center: left, radius: _barRadius),
        math.pi / 2,
        math.pi,
        false,
      )
      ..lineTo(right.dx, top)
      ..arcTo(
        Rect.fromCircle(center: right, radius: _barRadius),
        -math.pi / 2,
        math.pi,
        false,
      )
      ..lineTo(ringEdge, bottom)
      // Closes the small circle at the start of the bar.
      ..addArc(
        Rect.fromCircle(center: left, radius: _barRadius),
        -math.pi / 2,
        math.pi,
      );
  }

  static Path _firstPart(Path path, double amount) {
    if (amount >= 1) return path;
    final part = Path();
    for (final line in path.computeMetrics()) {
      part.addPath(line.extractPath(0, line.length * amount), Offset.zero);
    }
    return part;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth;
    canvas.scale(size.width / grid.width, size.height / grid.height);

    final ring = this.ring;
    if (ring != null) {
      final circle = Rect.fromCircle(center: _center, radius: ringRadius);
      final joint = math.asin(_innerRadius / ringRadius);
      final sweep = math.pi - ring * (math.pi / 2 - joint);
      canvas
        ..drawArc(circle, -math.pi / 2, sweep, false, paint)
        ..drawArc(circle, math.pi / 2, sweep, false, paint);
    }
    if (lines > 0) {
      final bar = _firstPart(_bar, lines);
      canvas
        ..drawPath(_firstPart(_innerCircle, lines), paint)
        ..drawPath(bar, paint)
        ..translate(_center.dx, _center.dy)
        ..rotate(math.pi)
        ..translate(-_center.dx, -_center.dy)
        ..drawPath(bar, paint);
    }
  }

  @override
  bool shouldRepaint(LogoPainter old) =>
      old.color != color || old.lines != lines || old.ring != ring;
}
