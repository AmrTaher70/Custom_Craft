import 'package:flutter/painting.dart';

/// The word that shops use for [color], such as "Navy".
String colorName(Color color) {
  final HSLColor(:hue, :saturation, :lightness) = HSLColor.fromColor(color);
  if (lightness < 0.13) return 'Black';
  if (lightness > 0.92) return 'White';
  if (saturation < 0.12) return 'Gray';
  if (hue >= 20 && hue < 55 && lightness > 0.6 && saturation < 0.6) {
    return 'Beige';
  }
  if (hue < 45 && lightness < 0.4 || hue < 50 && saturation < 0.35) {
    return hue < 12 && saturation > 0.45 ? 'Red' : 'Brown';
  }
  if (hue < 14 || hue >= 345) return lightness > 0.7 ? 'Pink' : 'Red';
  if (hue < 42) return 'Orange';
  if (hue < 68) return 'Yellow';
  if (hue < 178) return 'Green';
  if (hue < 255) return lightness < 0.25 ? 'Navy' : 'Blue';
  if (hue < 290) return 'Purple';
  return 'Pink';
}
