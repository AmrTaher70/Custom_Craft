import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// Draws [drawn] of [path] as a seam of thread. [shift] moves the stitches
/// along it, in stitches.
void paintSeam(
  Canvas canvas,
  Path path,
  Paint paint, {
  double drawn = 1,
  double shift = 0,
  double stitch = 9,
  double gap = 7,
}) {
  for (final line in path.computeMetrics()) {
    final end = line.length * drawn;
    for (var at = (shift % 1 - 1) * (stitch + gap);
        at < end;
        at += stitch + gap) {
      final from = math.max(0.0, at);
      final to = math.min(end, at + stitch);
      if (to > from) canvas.drawPath(line.extractPath(from, to), paint);
    }
  }
}

/// A thread from the design to something that was found.
class ThreadEnd {
  const ThreadEnd(this.point, this.drawn);

  final Offset point;

  /// From 0 to 1.
  final double drawn;
}

/// The search around a design: a ring that is sewn as the work goes on, a light
/// that moves over the design while it is looked at, and threads to what was
/// found.
class DiscoveryPainter extends CustomPainter {
  DiscoveryPainter({
    required this.center,
    required this.radius,
    required this.time,
    required this.sewn,
    required this.isScanning,
    required this.scanned,
    required this.ends,
    this.opacity = 1,
  }) : super(repaint: time);

  final Offset center;
  final double radius;

  /// Goes round from 0 to 1 for as long as something is being done.
  final Animation<double> time;

  /// How much of the ring is there.
  final double sewn;
  final bool isScanning;

  /// The design on the page.
  final Rect scanned;
  final List<ThreadEnd> ends;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final thread = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2
      ..color = AppColors.mint.withValues(alpha: 0.9 * opacity);
    final circle = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white.withValues(alpha: 0.1 * opacity),
    );
    if (sewn > 0) {
      paintSeam(
        canvas,
        Path()
          ..addArc(
            circle,
            time.value * 2 * math.pi - math.pi / 2,
            math.min(sewn, 0.9999) * 2 * math.pi,
          ),
        thread,
      );
    }
    for (final end in ends) {
      if (end.drawn <= 0) continue;
      final out = end.point - center;
      final start = center + out * 0.34;
      // A little slack, as thread has.
      final bend = Offset(-out.dy, out.dx) * 0.14;
      paintSeam(
        canvas,
        Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(
            (start.dx + end.point.dx) / 2 + bend.dx,
            (start.dy + end.point.dy) / 2 + bend.dy,
            end.point.dx,
            end.point.dy,
          ),
        thread,
        drawn: end.drawn,
        shift: time.value * 24,
        stitch: 6,
        gap: 5,
      );
    }
    if (isScanning) _paintScan(canvas);
  }

  void _paintScan(Canvas canvas) {
    // Down and up again, three times in a round.
    final t = time.value * 3 % 1;
    final y =
        scanned.top + scanned.height * (0.5 - 0.5 * math.cos(t * 2 * math.pi));
    final isDown = t < 0.5;
    const tail = 70.0;
    final trail = Rect.fromLTRB(
      scanned.left,
      isDown ? y - tail : y,
      scanned.right,
      isDown ? y : y + tail,
    );
    final sides = ui.Gradient.linear(
      scanned.centerLeft,
      scanned.centerRight,
      [
        AppColors.mint.withValues(alpha: 0),
        AppColors.mint.withValues(alpha: 0.95 * opacity),
        AppColors.mint.withValues(alpha: 0),
      ],
      [0, 0.5, 1],
    );
    canvas
      ..save()
      ..clipRect(scanned)
      ..drawRect(
        trail,
        Paint()
          ..shader = ui.Gradient.linear(
            isDown ? trail.bottomCenter : trail.topCenter,
            isDown ? trail.topCenter : trail.bottomCenter,
            [
              AppColors.mint.withValues(alpha: 0.22 * opacity),
              AppColors.mint.withValues(alpha: 0),
            ],
          ),
      )
      ..drawLine(
        Offset(scanned.left, y),
        Offset(scanned.right, y),
        Paint()
          ..shader = sides
          ..strokeWidth = 2,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(DiscoveryPainter old) => true;
}
