import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/surface/effect_painter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

const _longestSide = 2048.0;

/// Gets an uploaded file ready for a design. Vector files (SVG) become a sharp
/// PNG, which keeps what is see-through. Other files stay as they are.
Future<Uint8List> importPhoto(Uint8List bytes) async {
  if (!_isSvg(bytes)) return bytes;
  final info = await vg.loadPicture(SvgBytesLoader(bytes), null);
  final scale = _longestSide / info.size.longestSide;
  final image = await record(
    math.max(1, (info.size.width * scale).round()),
    math.max(1, (info.size.height * scale).round()),
    (canvas) => canvas
      ..scale(scale)
      ..drawPicture(info.picture),
  );
  info.picture.dispose();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

bool _isSvg(Uint8List bytes) {
  final start = utf8.decode(
    bytes.take(2000).toList(),
    allowMalformed: true,
  );
  return start.trimLeft().startsWith(RegExp('\ufeff?<')) &&
      start.contains(RegExp(r'<svg[\s>]'));
}
