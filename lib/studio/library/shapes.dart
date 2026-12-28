import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

// Every shape is drawn here instead of stored as a picture, so it is sharp at
// any size. Paths fill the square from (0, 0) to (1, 1).

const _whole = Rect.fromLTWH(0, 0, 1, 1);

Path circlePath() => Path()..addOval(_whole);

Path roundedPath([double radius = 0.12]) =>
    Path()..addRRect(RRect.fromRectAndRadius(_whole, Radius.circular(radius)));

Path squarePath() => Path()..addRect(_whole);

/// A shape with [corners] equal sides that stands on a side or on a corner.
Path polygonPath(int corners) => _fitted(
      Path()
        ..addPolygon(_ring(corners, (_) => 1, corners.isEven ? 0.5 : 0), true),
    );

/// [depth] is how far the inner corners are from the middle.
Path starPath(int points, double depth) => _fitted(
      Path()
        ..addPolygon(
          _ring(points * 2, (i) => i.isEven ? 1 : depth, 0),
          true,
        ),
    );

Path heartPath() => Path()
  ..moveTo(0.5, 0.97)
  ..cubicTo(0.18, 0.72, 0, 0.52, 0, 0.29)
  ..cubicTo(0, 0.12, 0.13, 0.02, 0.27, 0.02)
  ..cubicTo(0.37, 0.02, 0.46, 0.08, 0.5, 0.17)
  ..cubicTo(0.54, 0.08, 0.63, 0.02, 0.73, 0.02)
  ..cubicTo(0.87, 0.02, 1, 0.12, 1, 0.29)
  ..cubicTo(1, 0.52, 0.82, 0.72, 0.5, 0.97)
  ..close();

Path archPath() => Path()
  ..moveTo(0, 1)
  ..lineTo(0, 0.5)
  ..arcToPoint(const Offset(1, 0.5), radius: const Radius.circular(0.5))
  ..lineTo(1, 1)
  ..close();

Path blobPath() => _smooth(const [
      Offset(0.48, 0.02),
      Offset(0.8, 0.1),
      Offset(0.98, 0.42),
      Offset(0.88, 0.78),
      Offset(0.55, 0.96),
      Offset(0.2, 0.9),
      Offset(0.03, 0.58),
      Offset(0.15, 0.2),
    ]);

Path trianglePath() => Path()
  ..addPolygon(
      const [Offset(0.5, 0.04), Offset(1, 0.94), Offset(0, 0.94)], true);

Path diamondPath() => Path()
  ..addPolygon(
    const [
      Offset(0.5, 0),
      Offset(0.86, 0.5),
      Offset(0.5, 1),
      Offset(0.14, 0.5)
    ],
    true,
  );

Path ringPath() => Path()
  ..fillType = PathFillType.evenOdd
  ..addOval(_whole)
  ..addOval(_whole.deflate(0.16));

Path halfCirclePath() => Path()
  ..moveTo(0, 0.75)
  ..arcToPoint(const Offset(1, 0.75), radius: const Radius.circular(0.5))
  ..close();

Path crossPath() => Path()
  ..addPolygon(const [
    Offset(0.33, 0), Offset(0.67, 0), Offset(0.67, 0.33), Offset(1, 0.33), //
    Offset(1, 0.67), Offset(0.67, 0.67), Offset(0.67, 1), Offset(0.33, 1), //
    Offset(0.33, 0.67), Offset(0, 0.67), Offset(0, 0.33), Offset(0.33, 0.33), //
  ], true);

Path arrowPath() => Path()
  ..addPolygon(const [
    Offset(0, 0.36), Offset(0.55, 0.36), Offset(0.55, 0.12), Offset(1, 0.5), //
    Offset(0.55, 0.88), Offset(0.55, 0.64), Offset(0, 0.64), //
  ], true);

Path crescentPath() => Path.combine(
      PathOperation.difference,
      Path()..addOval(_whole),
      Path()..addOval(const Rect.fromLTWH(0.3, -0.08, 0.86, 0.86)),
    );

Path lightningPath() => Path()
  ..addPolygon(const [
    Offset(0.6, 0), Offset(0.16, 0.56), Offset(0.45, 0.56), //
    Offset(0.36, 1), Offset(0.84, 0.4), Offset(0.54, 0.4), //
  ], true);

Path dropPath() => Path()
  ..moveTo(0.5, 0)
  ..cubicTo(0.62, 0.24, 0.86, 0.42, 0.86, 0.65)
  ..arcToPoint(
    const Offset(0.14, 0.65),
    radius: const Radius.elliptical(0.36, 0.35),
  )
  ..cubicTo(0.14, 0.42, 0.38, 0.24, 0.5, 0)
  ..close();

Path cloudPath() => [
      const Rect.fromLTWH(0, 0.42, 0.38, 0.38),
      const Rect.fromLTWH(0.18, 0.2, 0.44, 0.44),
      const Rect.fromLTWH(0.5, 0.3, 0.36, 0.36),
      const Rect.fromLTWH(0.66, 0.46, 0.34, 0.34),
    ].fold(
      Path()..addRect(const Rect.fromLTWH(0.19, 0.5, 0.64, 0.3)),
      (cloud, puff) => Path.combine(
        PathOperation.union,
        cloud,
        Path()..addOval(puff),
      ),
    );

Path flowerPath() {
  var flower = Path();
  for (var i = 0; i < 6; i++) {
    final middle = const Offset(0.5, 0.5) +
        Offset.fromDirection(i * math.pi / 3 - math.pi / 2, 0.3);
    flower = Path.combine(
      PathOperation.union,
      flower,
      Path()..addOval(Rect.fromCircle(center: middle, radius: 0.2)),
    );
  }
  return Path.combine(
    PathOperation.difference,
    Path.combine(
      PathOperation.union,
      flower,
      Path()..addOval(_whole.deflate(0.25)),
    ),
    Path()..addOval(_whole.deflate(0.38)),
  );
}

Path speechPath() => Path.combine(
      PathOperation.union,
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0.08, 1, 0.64),
            const Radius.circular(0.16),
          ),
        ),
      Path()
        ..addPolygon(
          const [Offset(0.2, 0.68), Offset(0.24, 0.95), Offset(0.48, 0.7)],
          true,
        ),
    );

Path ribbonPath() => Path()
  ..addPolygon(const [
    Offset(0, 0.34), Offset(1, 0.34), Offset(0.88, 0.5), //
    Offset(1, 0.66), Offset(0, 0.66), Offset(0.12, 0.5), //
  ], true);

Path shieldPath() => Path()
  ..moveTo(0.5, 0)
  ..quadraticBezierTo(0.7, 0.13, 0.94, 0.14)
  ..lineTo(0.94, 0.5)
  ..cubicTo(0.94, 0.75, 0.75, 0.92, 0.5, 1)
  ..cubicTo(0.25, 0.92, 0.06, 0.75, 0.06, 0.5)
  ..lineTo(0.06, 0.14)
  ..quadraticBezierTo(0.3, 0.13, 0.5, 0)
  ..close();

Path roundedTrianglePath() => _softened(_ring(3, (_) => 1, 0), 0.25);

Path roundedHexagonPath() => _softened(_ring(6, (_) => 1, 0.5), 0.22);

Path roundedPentagonPath() => _softened(_ring(5, (_) => 1, 0), 0.25);

Path roundedStarPath() =>
    _softened(_ring(10, (i) => i.isEven ? 1 : 0.55, 0), 0.32);

Path roundedCrossPath() {
  final bar = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-0.5, -0.16, 1, 0.32),
        const Radius.circular(0.16),
      ),
    );
  return _fitted(
    Path.combine(
      PathOperation.union,
      bar.transform(_turned(math.pi / 4)),
      bar.transform(_turned(-math.pi / 4)),
    ),
  );
}

/// A flat corner at the top right and the bottom left.
Path leafPath() => Path()
  ..addRRect(
    RRect.fromRectAndCorners(
      _whole,
      topLeft: const Radius.circular(0.6),
      bottomRight: const Radius.circular(0.6),
    ),
  );

Path ticketPath() => [const Offset(0, 0.5), const Offset(1, 0.5)].fold(
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0.2, 1, 0.6),
            const Radius.circular(0.06),
          ),
        ),
      (ticket, bite) => Path.combine(
        PathOperation.difference,
        ticket,
        Path()..addOval(Rect.fromCircle(center: bite, radius: 0.1)),
      ),
    );

/// A circle with [count] waves around it.
Path scallopPath(int count, [double depth = 0.05]) => _fitted(
      _smooth([
        for (var i = 0; i < count * 4; i++)
          Offset.fromDirection(
            i * math.pi / 2 / count,
            1 + depth * math.cos(i * math.pi / 2),
          ),
      ]),
    );

/// Draws in the square from (0, 0) to (1, 1).
typedef ShapeDrawer = void Function(Canvas canvas, Color color);

Paint _line(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fill(Color color, [double opacity = 1]) =>
    Paint()..color = color.withValues(alpha: opacity);

// Decorations, made of several pieces.

void drawStripes(Canvas canvas, Color color) {
  for (var i = 0; i < 5; i++) {
    canvas.drawRect(Rect.fromLTWH(0, i * 0.22, 1, 0.12), _fill(color));
  }
}

void drawDots(Canvas canvas, Color color) {
  for (var y = 0; y < 6; y++) {
    for (var x = 0; x < 6; x++) {
      canvas.drawCircle(
        Offset(0.06 + x * 0.176, 0.06 + y * 0.176),
        0.045,
        _fill(color),
      );
    }
  }
}

/// Dots that become smaller, as in old newspapers.
void drawHalftone(Canvas canvas, Color color) {
  for (var y = 0; y < 10; y++) {
    for (var x = 0; x < 10; x++) {
      canvas.drawCircle(
        Offset(0.05 + x * 0.1, 0.05 + y * 0.1),
        0.047 * (1 - y / 10.5),
        _fill(color),
      );
    }
  }
}

void drawWaves(Canvas canvas, Color color) {
  for (var i = 0; i < 4; i++) {
    final y = 0.2 + i * 0.2;
    final wave = Path()..moveTo(0.04, y);
    for (var x = 0; x < 4; x++) {
      wave.relativeQuadraticBezierTo(0.115, x.isEven ? -0.16 : 0.16, 0.23, 0);
    }
    canvas.drawPath(wave, _line(color, 0.05));
  }
}

void drawZigzag(Canvas canvas, Color color) {
  for (var i = 0; i < 3; i++) {
    canvas.drawPath(
      Path()
        ..addPolygon([
          for (var x = 0; x < 9; x++)
            Offset(
                0.04 + x * 0.115, 0.24 + i * 0.26 + (x.isEven ? 0.07 : -0.07)),
        ], false),
      _line(color, 0.05),
    );
  }
}

void drawRays(Canvas canvas, Color color) {
  for (var i = 0; i < 16; i++) {
    final direction = i * math.pi / 8;
    canvas.drawLine(
      const Offset(0.5, 0.5) + Offset.fromDirection(direction, 0.27),
      const Offset(0.5, 0.5) +
          Offset.fromDirection(direction, i.isEven ? 0.47 : 0.38),
      _line(color, 0.045),
    );
  }
}

void drawFrame(Canvas canvas, Color color) {
  for (final (inset, width) in [(0.03, 0.05), (0.1, 0.02)]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          _whole.deflate(inset), const Radius.circular(0.08)),
      _line(color, width),
    );
  }
}

void drawBrackets(Canvas canvas, Color color) {
  for (final x in [1.0, -1.0]) {
    for (final y in [1.0, -1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(0.5 + 0.46 * x, 0.5 + 0.22 * y)
          ..lineTo(0.5 + 0.46 * x, 0.5 + 0.46 * y)
          ..lineTo(0.5 + 0.22 * x, 0.5 + 0.46 * y),
        _line(color, 0.06),
      );
    }
  }
}

void drawLaurel(Canvas canvas, Color color) {
  for (final side in [1.0, -1.0]) {
    canvas
      ..save()
      ..translate(0.5, 0.5)
      ..scale(side, 1)
      ..drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 0.36),
        -0.9,
        2.35,
        false,
        _line(color, 0.022),
      );
    for (var i = 0; i < 7; i++) {
      final angle = -0.85 + i * 0.36;
      for (final (radius, lean) in [(0.43, 0.5), (0.29, -0.5)]) {
        canvas
          ..save()
          ..translate(
            math.cos(angle) * radius,
            math.sin(angle) * radius,
          )
          ..rotate(angle - math.pi / 2 + lean)
          ..drawOval(
            Rect.fromCenter(center: Offset.zero, width: 0.15, height: 0.062),
            _fill(color),
          )
          ..restore();
      }
    }
    canvas.restore();
  }
}

void drawDivider(Canvas canvas, Color color) {
  canvas
    ..drawLine(
        const Offset(0.02, 0.5), const Offset(0.38, 0.5), _line(color, 0.025))
    ..drawLine(
        const Offset(0.62, 0.5), const Offset(0.98, 0.5), _line(color, 0.025))
    ..drawPath(
      diamondPath().transform(_place(0.43, 0.43, 0.14)),
      _fill(color),
    );
}

void drawSparkles(Canvas canvas, Color color) {
  for (final (x, y, size) in [
    (0.02, 0.28, 0.62),
    (0.6, 0.02, 0.36),
    (0.66, 0.64, 0.28),
  ]) {
    canvas.drawPath(
      _sparkle().transform(_place(x, y, size)),
      _fill(color),
    );
  }
}

void drawConfetti(Canvas canvas, Color color) {
  final random = math.Random(4);
  for (var i = 0; i < 34; i++) {
    canvas
      ..save()
      ..translate(
          0.05 + random.nextDouble() * 0.9, 0.05 + random.nextDouble() * 0.9)
      ..rotate(random.nextDouble() * math.pi);
    if (i % 3 == 0) {
      canvas.drawCircle(Offset.zero, 0.032, _fill(color));
    } else {
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 0.11, height: 0.038),
        _fill(color, i.isEven ? 1 : 0.6),
      );
    }
    canvas.restore();
  }
}

// Small pictures. Lighter tones of the one colour give them depth.

void drawSunset(Canvas canvas, Color color) {
  canvas
    ..save()
    ..clipPath(circlePath());
  var y = 0.0;
  for (final (height, gap) in [
    (0.5, 0.025), (0.1, 0.035), (0.08, 0.045), (0.06, 0.05), (0.05, 0.06), //
  ]) {
    canvas.drawRect(Rect.fromLTWH(0, y, 1, height), _fill(color));
    y += height + gap;
  }
  canvas.restore();
}

void drawMountains(Canvas canvas, Color color) {
  canvas
    ..drawCircle(const Offset(0.7, 0.26), 0.12, _fill(color, 0.55))
    ..drawPath(
      Path()
        ..addPolygon(
          const [Offset(0.36, 0.88), Offset(0.7, 0.4), Offset(1, 0.88)],
          true,
        ),
      _fill(color, 0.6),
    )
    ..drawPath(
      Path()
        ..addPolygon(
          const [Offset(0, 0.88), Offset(0.38, 0.22), Offset(0.76, 0.88)],
          true,
        ),
      _fill(color),
    )
    ..drawPath(
      Path()
        ..addPolygon(const [
          Offset(0.38, 0.22), Offset(0.27, 0.41), Offset(0.34, 0.46), //
          Offset(0.39, 0.4), Offset(0.44, 0.47), Offset(0.49, 0.41), //
        ], true),
      Paint()..blendMode = BlendMode.clear,
    );
}

void drawRainbow(Canvas canvas, Color color) {
  for (var i = 0; i < 4; i++) {
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0.5, 0.76), radius: 0.45 - i * 0.1),
      math.pi,
      math.pi,
      false,
      _line(color.withValues(alpha: 1 - i * 0.2), 0.065),
    );
  }
}

void drawOcean(Canvas canvas, Color color) {
  canvas
    ..save()
    ..clipPath(circlePath())
    ..drawCircle(const Offset(0.5, 0.42), 0.2, _fill(color, 0.5));
  for (final (i, opacity) in [0.45, 0.7, 1.0].indexed) {
    final y = 0.5 + i * 0.16;
    final wave = Path()..moveTo(-0.1 - i * 0.1, y);
    for (var x = 0; x < 6; x++) {
      wave.relativeQuadraticBezierTo(0.12, x.isEven ? -0.1 : 0.1, 0.24, 0);
    }
    canvas.drawPath(
      wave
        ..lineTo(1.2, 1.2)
        ..lineTo(-0.2, 1.2)
        ..close(),
      _fill(color, opacity),
    );
  }
  canvas.restore();
}

void drawPlanet(Canvas canvas, Color color) {
  canvas
    ..drawCircle(const Offset(0.5, 0.5), 0.28, _fill(color))
    ..drawCircle(
      const Offset(0.41, 0.42),
      0.05,
      Paint()..blendMode = BlendMode.clear,
    )
    ..save()
    ..translate(0.5, 0.5)
    ..rotate(-0.4)
    ..drawArc(
      Rect.fromCenter(center: Offset.zero, width: 0.94, height: 0.3),
      -0.45,
      math.pi + 0.9,
      false,
      _line(color.withValues(alpha: 0.7), 0.045),
    )
    ..restore();
}

void drawCassette(Canvas canvas, Color color) {
  final hole = Paint()..blendMode = BlendMode.clear;
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0.18, 1, 0.64),
        const Radius.circular(0.07),
      ),
      _fill(color),
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0.1, 0.28, 0.8, 0.32),
        const Radius.circular(0.04),
      ),
      hole,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0.18, 0.35, 0.64, 0.18),
        const Radius.circular(0.09),
      ),
      _fill(color, 0.8),
    )
    ..drawCircle(const Offset(0.3, 0.44), 0.05, hole)
    ..drawCircle(const Offset(0.7, 0.44), 0.05, hole)
    ..drawPath(
      Path()
        ..addPolygon(const [
          Offset(0.24, 0.82), Offset(0.3, 0.68), //
          Offset(0.7, 0.68), Offset(0.76, 0.82), //
        ], true),
      hole,
    );
}

void drawBadge(Canvas canvas, Color color) {
  canvas
    ..drawPath(starPath(20, 0.9), _fill(color))
    ..drawCircle(
      const Offset(0.5, 0.5),
      0.36,
      _line(color, 0.02)..blendMode = BlendMode.clear,
    )
    ..drawPath(
      starPath(5, 0.42).transform(_place(0.31, 0.3, 0.38)),
      Paint()..blendMode = BlendMode.clear,
    );
}

Float64List _place(double x, double y, double size) => Float64List.fromList([
      size, 0, 0, 0, //
      0, size, 0, 0, //
      0, 0, 1, 0, //
      x, y, 0, 1, //
    ]);

Path _sparkle() => Path()
  ..moveTo(0.5, 0)
  ..quadraticBezierTo(0.54, 0.46, 1, 0.5)
  ..quadraticBezierTo(0.54, 0.54, 0.5, 1)
  ..quadraticBezierTo(0.46, 0.54, 0, 0.5)
  ..quadraticBezierTo(0.46, 0.46, 0.5, 0)
  ..close();

/// Turns a path into something that can be drawn.
ShapeDrawer filled(Path Function() path) =>
    (canvas, color) => canvas.drawPath(path(), _fill(color));

List<Offset> _ring(int count, double Function(int i) radius, double offset) => [
      for (var i = 0; i < count; i++)
        Offset.fromDirection(
          (i + offset) * 2 * math.pi / count - math.pi / 2,
          radius(i),
        ),
    ];

Float64List _turned(double angle) => Float64List.fromList([
      math.cos(angle), math.sin(angle), 0, 0, //
      -math.sin(angle), math.cos(angle), 0, 0, //
      0, 0, 1, 0, //
      0, 0, 0, 1, //
    ]);

/// Rounds the corners of a [_ring]. [cut] is the part of each side that is
/// taken by one corner.
Path _softened(List<Offset> corners, double cut) {
  final n = corners.length;
  final path = Path();
  for (var i = 0; i < n; i++) {
    final corner = corners[i];
    final from = Offset.lerp(corner, corners[(i + n - 1) % n], cut)!;
    final to = Offset.lerp(corner, corners[(i + 1) % n], cut)!;
    i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
    path.quadraticBezierTo(corner.dx, corner.dy, to.dx, to.dy);
  }
  return _fitted(path..close());
}

/// Stretches nothing: the longer side fills the square, the other is centred.
Path _fitted(Path path) {
  final bounds = path.getBounds();
  final scale = 1 / bounds.longestSide;
  return path.transform(
    Float64List.fromList([
      scale, 0, 0, 0, //
      0, scale, 0, 0, //
      0, 0, 1, 0, //
      0.5 - bounds.center.dx * scale, 0.5 - bounds.center.dy * scale, 0, 1, //
    ]),
  );
}

/// A closed curve through [points].
Path _smooth(List<Offset> points) {
  final n = points.length;
  final path = Path()..moveTo(points[0].dx, points[0].dy);
  for (var i = 0; i < n; i++) {
    final (before, from) = (points[(i + n - 1) % n], points[i]);
    final (to, after) = (points[(i + 1) % n], points[(i + 2) % n]);
    final a = from + (to - before) / 6;
    final b = to - (after - from) / 6;
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, to.dx, to.dy);
  }
  return path..close();
}
