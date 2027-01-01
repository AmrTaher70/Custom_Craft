import 'dart:math' as math;
import 'dart:ui' as ui;

/// A color in CIELAB, where distances are about as large as the eye sees them.
class LabColor {
  const LabColor._(this.l, this.a, this.b);

  /// From red, green and blue of 0 to 255.
  factory LabColor(num red, num green, num blue) {
    double linear(num value) {
      final v = value / 255;
      return v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    double bend(double t) =>
        t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
    final (r, g, b) = (linear(red), linear(green), linear(blue));
    final x = bend((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047);
    final y = bend(0.2126 * r + 0.7152 * g + 0.0722 * b);
    final z = bend((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883);
    return LabColor._(116 * y - 16, 500 * (x - y), 200 * (y - z));
  }

  factory LabColor.of(ui.Color color) =>
      LabColor(color.r * 255, color.g * 255, color.b * 255);

  /// Lightness, from 0 to 100.
  final double l;
  final double a;
  final double b;

  /// How far it is from gray.
  double get chroma => math.sqrt(a * a + b * b);

  /// From 0 to 360.
  double get hue => math.atan2(b, a) * 180 / math.pi % 360;

  double distanceTo(LabColor other) => math.sqrt(
        math.pow(l - other.l, 2) +
            math.pow(a - other.a, 2) +
            math.pow(b - other.b, 2),
      );
}
