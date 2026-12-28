import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// The width of an exported picture for one unit of height.
const pictureAspect = 1029 / 1221;

/// Browsers and phones cannot make pictures that are larger than this.
const maxPicture = 4096;

/// How [count] pictures of [height] pixels are put together in one. They get
/// smaller when the whole would be too large.
({int columns, int rows, Size cell}) layoutFor(int count, int height) {
  final columns = count == 4 ? 2 : math.min(count, 3);
  final rows = (count / columns).ceil();
  final cellHeight = [
    height,
    maxPicture ~/ rows,
    (maxPicture / columns / pictureAspect).floor(),
  ].reduce(math.min);
  final width = (cellHeight * pictureAspect).floor();
  return (
    columns: columns,
    rows: rows,
    cell: Size(width.toDouble(), cellHeight.toDouble()),
  );
}

/// Paints pictures of the product, side by side, on [background].
///
/// See-through without a background.
class PictureSheet {
  PictureSheet(this.count, int height, {this.background})
      : _layout = layoutFor(count, height) {
    _canvas = Canvas(_recorder);
  }

  final int count;
  final Decoration? background;
  final ({int columns, int rows, Size cell}) _layout;
  final _recorder = ui.PictureRecorder();
  late final Canvas _canvas;
  int _added = 0;

  /// The size that each picture must have.
  Size get cell => _layout.cell;

  void add(ui.Image image) {
    final row = _added ~/ _layout.columns;
    final column = _added % _layout.columns;
    // A last row that is not full is centred.
    final inRow = math.min(_layout.columns, count - row * _layout.columns);
    final indent = (_layout.columns - inRow) * cell.width / 2;
    final offset = Offset(
      (indent + column * cell.width).roundToDouble(),
      row * cell.height,
    );
    _added++;
    if (background case final background?) {
      background.createBoxPainter(() {}).paint(
            _canvas,
            offset,
            ImageConfiguration(size: cell),
          );
    }
    _canvas.drawImage(image, offset, Paint());
  }

  Future<ui.Image> finish() async {
    final recording = _recorder.endRecording();
    final image = await recording.toImage(
      cell.width.round() * _layout.columns,
      cell.height.round() * _layout.rows,
    );
    recording.dispose();
    return image;
  }
}
