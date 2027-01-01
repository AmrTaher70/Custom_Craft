import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

const _longestSide = 448;

/// A small picture of a design on white, without the empty space around it, as
/// shops show their products. Search engines compare it with theirs.
Future<Uint8List> searchPicture(Uint8List design) async {
  final codec = await ui.instantiateImageCodec(design);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final data = (await image.toByteData())!;
  final size = ui.Size(image.width.toDouble(), image.height.toDouble());
  final area =
      _visiblePart(data, image.width, image.height) ?? (ui.Offset.zero & size);
  final scale = _longestSide / area.longestSide;
  final paper = ui.Size(area.width * scale, area.height * scale);
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xffffffff), ui.BlendMode.src)
    ..drawImageRect(
      image,
      area,
      ui.Offset.zero & paper,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final small = await recorder.endRecording().toImage(
        math.max(1, paper.width.round()),
        math.max(1, paper.height.round()),
      );
  final png = await small.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  small.dispose();
  return png!.buffer.asUint8List();
}

ui.Rect? _visiblePart(ByteData pixels, int width, int height) {
  var (left, top, right, bottom) = (width, height, -1, -1);
  // Every second pixel is enough for this.
  for (var y = 0; y < height; y += 2) {
    for (var x = 0; x < width; x += 2) {
      if (pixels.getUint8((y * width + x) * 4 + 3) < 24) continue;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
    }
  }
  if (right < 0) return null;
  const margin = 12;
  return ui.Rect.fromLTRB(
    math.max(0, left - margin).toDouble(),
    math.max(0, top - margin).toDouble(),
    math.min(width, right + margin).toDouble(),
    math.min(height, bottom + margin).toDouble(),
  );
}
