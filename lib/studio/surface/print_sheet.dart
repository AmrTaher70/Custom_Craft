import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/surface/print_files.dart';
import 'package:flutter/painting.dart';

/// One file on the print sheet.
class SheetArea {
  const SheetArea({
    required this.area,
    required this.picture,
    required this.lines,
  });

  final PrintArea area;
  final ui.Image picture;

  /// Its size and what to look out for.
  final List<String> lines;
}

/// One picture that tells a print shop what goes where and how large. [facts]
/// are about the whole order, and [notes] are at its end.
Future<ui.Image> drawPrintSheet({
  required String title,
  required List<(String, String)> facts,
  required Color cloth,
  required List<SheetArea> areas,
  required List<String> notes,
  String? fontFamily,
}) async {
  const width = 1654.0; // A4 at 200 dots per inch.
  const margin = 100.0;
  const drawing = Size(560, 560);
  const ink = Color(0xff1E454E);

  TextPainter text(
    String words,
    double size, {
    bool isBold = false,
    double space = width - margin * 2,
  }) =>
      TextPainter(
        text: TextSpan(
          text: words,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: size,
            height: 1.35,
            color: ink,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: space);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xffffffff), BlendMode.src);
  var y = margin;
  void write(TextPainter words, {double x = margin, double after = 0}) {
    words.paint(canvas, Offset(x, y));
    y += words.height + after;
    words.dispose();
  }

  write(text('Print sheet', 32));
  write(text(title, 60, isBold: true), after: 24);
  for (final (name, value) in facts) {
    write(text('$name: $value', 32));
  }
  y += 12;
  final swatch = Rect.fromLTWH(margin, y, 220, 56);
  canvas
    ..drawRect(swatch, Paint()..color = cloth)
    ..drawRect(
      swatch,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  y += 110;

  for (final SheetArea(:area, :picture, :lines) in areas) {
    final top = y;
    PrintFiles.paintPlace(
      canvas,
      Offset(margin, top) & drawing,
      area,
      picture,
      cloth,
    );
    final x = margin + drawing.width + 60;
    final space = width - margin - x;
    write(text(area.label, 44, isBold: true, space: space), x: x, after: 8);
    for (final line in lines) {
      write(text(line, 30, space: space), x: x, after: 8);
    }
    y = math.max(y, top + drawing.height) + 70;
  }
  for (final note in notes) {
    write(text(note, 28), after: 8);
  }
  final recording = recorder.endRecording();
  final image = await recording.toImage(width.round(), (y + margin).ceil());
  recording.dispose();
  return image;
}
