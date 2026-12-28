import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// The most important colours of the photo in [bytes], the largest first.
Future<List<Color>> colorsOfPhoto(Uint8List bytes, {int count = 8}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  // Small enough to be quick, and it averages the noise away.
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) =>
        const ui.TargetImageSize(width: 72, height: 72),
  );
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final data = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  image.dispose();
  return mainColors(data!.buffer.asUint8List(), count: count);
}

/// The same for pixels of four bytes each: red, green, blue and alpha.
List<Color> mainColors(Uint8List rgba, {int count = 8}) {
  // Pixels that are nearly alike share a box, which has their average.
  final boxes = <int, List<int>>{};
  for (var i = 0; i < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final (r, g, b) = (rgba[i], rgba[i + 1], rgba[i + 2]);
    final box = boxes[(r >> 4) << 8 | (g >> 4) << 4 | b >> 4] ??= [0, 0, 0, 0];
    box[0] += r;
    box[1] += g;
    box[2] += b;
    box[3]++;
  }
  final found = [
    for (final [r, g, b, n] in boxes.values)
      (Color.fromARGB(255, r ~/ n, g ~/ n, b ~/ n), n),
  ]..sort((a, b) => _weight(b).compareTo(_weight(a)));

  final result = <Color>[];
  for (final (color, _) in found) {
    if (result.every((other) => _distance(color, other) > 0.16)) {
      result.add(color);
      if (result.length == count) break;
    }
  }
  return result;
}

/// Bright colours are noticed more than their share of the photo.
double _weight((Color, int) box) {
  final (color, count) = box;
  return count * (0.4 + HSVColor.fromColor(color).saturation);
}

double _distance(Color a, Color b) =>
    Offset(Offset(a.r - b.r, a.g - b.g).distance, a.b - b.b).distance;
