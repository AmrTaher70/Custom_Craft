import 'dart:math' as math;
import 'dart:typed_data';

/// Makes the background of a photo see-through, if it is plain.
///
/// The background is what looks like the edge of the photo and is connected to
/// it. This works for product photos, logos and drawings, not for a person in
/// front of a street.
class BackgroundRemover {
  BackgroundRemover(this.rgba, this.width, this.height);

  /// Four bytes for each pixel: red, green, blue and alpha.
  final Uint8List rgba;
  final int width;
  final int height;

  late final List<(int, int, int)> _backgrounds = _colorsOfEdge();

  /// The most common colours along the edge of the photo.
  List<(int, int, int)> _colorsOfEdge() {
    final boxes = <int, List<int>>{};
    void count(int x, int y) {
      final i = (y * width + x) * 4;
      if (rgba[i + 3] < 128) return;
      final key =
          (rgba[i] >> 5) << 6 | (rgba[i + 1] >> 5) << 3 | rgba[i + 2] >> 5;
      final box = boxes[key] ??= [0, 0, 0, 0];
      for (var k = 0; k < 3; k++) {
        box[k] += rgba[i + k];
      }
      box[3]++;
    }

    for (var x = 0; x < width; x++) {
      count(x, 0);
      count(x, height - 1);
    }
    for (var y = 0; y < height; y++) {
      count(0, y);
      count(width - 1, y);
    }
    final sorted = boxes.values.toList()..sort((a, b) => b[3].compareTo(a[3]));
    final all = sorted.fold(0, (sum, box) => sum + box[3]);
    return [
      for (final [r, g, b, n] in sorted.take(4))
        if (n > all * 0.08) (r ~/ n, g ~/ n, b ~/ n),
    ];
  }

  /// How different a pixel is from the background, from 0 to 1.
  double _difference(int pixel) {
    final i = pixel * 4;
    var best = double.infinity;
    for (final (r, g, b) in _backgrounds) {
      final (dr, dg, db) = (rgba[i] - r, rgba[i + 1] - g, rgba[i + 2] - b);
      best = math.min(best, (dr * dr + dg * dg + db * db).toDouble());
    }
    return math.sqrt(best / (3 * 255 * 255));
  }

  /// The photo without its background. A larger [tolerance], from 0 to 1, also
  /// removes colours that are less alike. With [isInsideToo], holes such as the
  /// one in a handle are cut out as well.
  Uint8List remove({required double tolerance, bool isInsideToo = false}) {
    final result = Uint8List.fromList(rgba);
    if (_backgrounds.isEmpty) return result;
    final count = width * height;
    final near = Uint8List(count);
    for (var i = 0; i < count; i++) {
      if (rgba[i * 4 + 3] < 8 || _difference(i) <= tolerance) near[i] = 1;
    }
    final gone = isInsideToo ? near : _connectedToEdge(near);

    for (var i = 0; i < count; i++) {
      if (gone[i] == 1) {
        result[i * 4 + 3] = 0;
        continue;
      }
      // Pixels at the edge are a mix of both, so they become half clear.
      final x = i % width;
      final isAtEdge = x > 0 && gone[i - 1] == 1 ||
          x < width - 1 && gone[i + 1] == 1 ||
          i >= width && gone[i - width] == 1 ||
          i < count - width && gone[i + width] == 1;
      if (!isAtEdge) continue;
      final over = (_difference(i) - tolerance) / math.max(0.12, tolerance);
      final opacity = (0.25 + over).clamp(0.0, 1.0);
      result[i * 4 + 3] = (rgba[i * 4 + 3] * opacity).round();
    }
    return result;
  }

  Uint8List _connectedToEdge(Uint8List near) {
    final reached = Uint8List(near.length);
    final queue = <int>[];
    void visit(int pixel) {
      if (near[pixel] == 0 || reached[pixel] == 1) return;
      reached[pixel] = 1;
      queue.add(pixel);
    }

    for (var x = 0; x < width; x++) {
      visit(x);
      visit((height - 1) * width + x);
    }
    for (var y = 0; y < height; y++) {
      visit(y * width);
      visit(y * width + width - 1);
    }
    while (queue.isNotEmpty) {
      final pixel = queue.removeLast();
      final x = pixel % width;
      if (x > 0) visit(pixel - 1);
      if (x < width - 1) visit(pixel + 1);
      if (pixel >= width) visit(pixel - width);
      if (pixel < near.length - width) visit(pixel + width);
    }
    return reached;
  }
}
