import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/studio/library/library.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/effect_painter.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';

/// The finished print of one element.
class PrintPicture {
  const PrintPicture(this.image, this.spread);

  final ui.Image image;

  /// Width of the picture divided by the width of the element. Borders and
  /// shadows reach outside of the element.
  final double spread;
}

/// Turns what an element shows into a picture that can be printed, and keeps
/// the pictures that are in use.
class ElementPictures {
  ElementPictures(
    this.loadFile, {
    AssetBundle? bundle,
    this.longestSide = 2048,
    this.drawnSide,
  }) : _bundle = bundle ?? rootBundle;

  /// How many pixels a finished picture has at most.
  final double longestSide;

  /// How large text, shapes and drawings are made before their effects, for
  /// files that need an exact size. Null for what is good on a screen.
  final double? drawnSide;

  /// Finds the bytes of an [ImageContent].
  final Future<Uint8List> Function(String file) loadFile;
  final AssetBundle _bundle;

  /// What elements show, before their effects. The key is the content.
  final Map<String, Future<ui.Image>> _sources = {};

  /// Sizes of finished sources, so that touches need not wait for them.
  final Map<String, Size> _sizes = {};
  final Map<String, Future<PrintPicture>> _pictures = {};

  static const _fontSize = 160.0;

  /// The picture before any effects.
  Future<ui.Image> sourceOf(ElementContent content) {
    final key = _keyOf(content);
    return _remember(_sources, key, () async {
      final image = await _draw(content);
      _sizes[key] = Size(image.width.toDouble(), image.height.toDouble());
      return image;
    });
  }

  /// What is printed.
  Future<PrintPicture> pictureOf(DesignElement element) =>
      _remember(_pictures, _pictureKeyOf(element), () async {
        final source = await sourceOf(element.content);
        final (image, spread) = await applyEffects(
          element.effects,
          source,
          longestSide: longestSide,
        );
        return PrintPicture(image, spread);
      });

  static Future<T> _remember<T>(
    Map<String, Future<T>> store,
    String key,
    Future<T> Function() make,
  ) =>
      store[key] ??= make().onError<Object>((error, stack) {
        store.remove(key); // Try again next time.
        Error.throwWithStackTrace(error, stack);
      });

  /// Height divided by width, without borders and shadows. One until the
  /// picture is ready.
  double aspectOf(DesignElement element) {
    final source = _sizes[_keyOf(element.content)];
    if (source == null) return 1;
    final size = sizeAfter(element.effects, source);
    return size.height / size.width;
  }

  /// [element] with other effects. What it shows keeps its scale, so a cropped
  /// photo becomes smaller and a pattern becomes larger.
  DesignElement withEffects(DesignElement element, Effects effects) {
    final source = _sizes[_keyOf(element.content)] ?? const Size.square(1);
    return element.copyWith(
      effects: effects,
      width: element.width *
          sizeAfter(effects, source).width /
          sizeAfter(element.effects, source).width,
    );
  }

  /// How wide [content] should become when it replaces [old] at [width]
  /// metres. Text keeps the size of its letters.
  Future<double> widthFor(
    ElementContent content,
    ElementContent old,
    double width,
  ) async {
    if (content is! TextContent || old is! TextContent) return width;
    final (before, after) = (_layOut(old), _layOut(content));
    final ratio = after.width / before.width;
    before.dispose();
    after.dispose();
    return width * ratio;
  }

  /// Forgets the pictures that none of [elements] needs.
  void keepOnly(Iterable<DesignElement> elements) {
    final used = {for (final element in elements) _keyOf(element.content)};
    final printed = {for (final element in elements) _pictureKeyOf(element)};
    _sources.removeWhere((key, source) {
      if (used.contains(key)) return false;
      source.then((image) => image.dispose(), onError: (_) {});
      _sizes.remove(key);
      return true;
    });
    _pictures.removeWhere((key, picture) {
      if (printed.contains(key)) return false;
      picture.then((picture) => picture.image.dispose(), onError: (_) {});
      return true;
    });
  }

  void dispose() => keepOnly(const []);

  static String _pictureKeyOf(DesignElement element) =>
      '${_keyOf(element.content)} ${element.effects.toJson()}';

  static String _keyOf(ElementContent content) =>
      '${content.type} ${content.toJson()}';

  Future<ui.Image> _draw(ElementContent content) => switch (content) {
        TextContent() => _drawText(content),
        ImageContent(:final file) => _decode(file),
        PictureContent(:final asset) when Library.has(asset) =>
          _drawFromLibrary(content),
        PictureContent() => _drawPicture(content),
        DrawingContent() => _drawStrokes(content),
        QrContent() => _drawQr(content),
      };

  Future<ui.Image> _decode(String file) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(await loadFile(file));
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final most = math.max(longestSide, drawnSide ?? 0);
        final scale = math.min(1, most / math.max(width, height));
        return ui.TargetImageSize(
          width: math.max(1, (width * scale).round()),
          height: math.max(1, (height * scale).round()),
        );
      },
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  Future<ui.Image> _drawPicture(PictureContent content) async {
    final data = await _bundle.load(content.asset);
    final codec = await ui.instantiateImageCodec(Uint8List.sublistView(data));
    final source = (await codec.getNextFrame()).image;
    codec.dispose();
    final picture = await record(source.width, source.height, (canvas) {
      canvas.drawImage(
        source,
        Offset.zero,
        Paint()..colorFilter = ColorFilter.mode(content.color, BlendMode.srcIn),
      );
    });
    source.dispose();
    return picture;
  }

  Future<ui.Image> _drawText(TextContent content) async {
    await TextFonts.load(content.font, content.text);
    final text = _layOut(content);
    // Some letters reach outside of their line, so leave room around them.
    const margin = _fontSize * 0.15;
    final (width, height) = (text.width + margin * 2, text.height + margin * 2);
    final longest = math.max(width, height);
    final scale = drawnSide == null
        ? math.min(1.0, longestSide / longest)
        : drawnSide! / longest;
    final picture = await record(
      (width * scale).ceil(),
      (height * scale).ceil(),
      (canvas) {
        canvas.scale(scale);
        text.paint(canvas, const Offset(margin, margin));
      },
    );
    text.dispose();
    return picture;
  }

  static TextPainter _layOut(TextContent content) => TextPainter(
        text: TextSpan(
          text: content.text,
          style: TextFonts.style(
            content.font,
            content.text,
            fontSize: _fontSize,
            color: content.color,
          ),
        ),
        textAlign: content.align,
        textDirection: TextFonts.directionOf(content.text),
      )..layout();

  double get _drawnSize => drawnSide ?? 1024;

  Future<ui.Image> _drawFromLibrary(PictureContent content) async {
    final size = _drawnSize;
    final item = (await Library.load()).item(content.asset);
    switch (item) {
      case ShapeItem():
        return record(size.round(), size.round(), (canvas) {
          canvas.scale(size);
          item.draw(canvas, content.color);
        });
      case IconItem():
        final icon = await item.picture();
        final image = await record(size.round(), size.round(), (canvas) {
          canvas
            ..saveLayer(
              null,
              Paint()
                ..colorFilter =
                    ColorFilter.mode(content.color, BlendMode.srcIn),
            )
            ..scale(size / 32)
            ..drawPicture(icon)
            ..restore();
        });
        icon.dispose();
        return image;
    }
  }

  Future<ui.Image> _drawStrokes(DrawingContent content) {
    final scale = _drawnSize / math.max(1, content.aspect);
    return record(
      scale.ceil(),
      (scale * content.aspect).ceil(),
      (canvas) {
        canvas.scale(scale);
        paintStrokes(canvas, content.strokes);
      },
    );
  }

  Future<ui.Image> _drawQr(QrContent content) {
    // Whole pixels for each square.
    final count = _qrSquares(content);
    final size = count * (_drawnSize / count).ceil();
    return record(
      size,
      size,
      (canvas) => paintQr(canvas, Size.square(size.toDouble()), content),
    );
  }
}

QrImage _qrOf(QrContent content) => QrImage(
      QrCode(
        payload: QrPayload.fromString(content.data),
        errorCorrectLevel: QrErrorCorrectLevel.medium,
      ),
    );

/// Phones need an empty edge to find the code.
int _qrEdge(QrContent content) => content.background == null ? 0 : 4;

int _qrSquares(QrContent content) =>
    _qrOf(content).moduleCount + _qrEdge(content) * 2;

/// Fills a square [size] with a QR code.
void paintQr(Canvas canvas, Size size, QrContent content) {
  final code = _qrOf(content);
  final edge = _qrEdge(content);
  if (content.background case final background?) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
  }
  // No smoothing, or thin lines show between the squares.
  final paint = Paint()
    ..color = content.color
    ..isAntiAlias = false;
  final square = size.width / (code.moduleCount + edge * 2);
  for (var row = 0; row < code.moduleCount; row++) {
    for (var column = 0; column < code.moduleCount; column++) {
      if (!code.isDark(row, column)) continue;
      canvas.drawRect(
        Rect.fromLTWH(
          (column + edge) * square,
          (row + edge) * square,
          square,
          square,
        ),
        paint,
      );
    }
  }
}

/// Draws [strokes] in a square that is one wide.
void paintStrokes(Canvas canvas, List<Stroke> strokes) {
  for (final stroke in strokes) {
    final points = stroke.points;
    final paint = Paint()
      ..color = stroke.color
      ..strokeWidth = stroke.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    // Curves through the middles look smoother than the finger's own path.
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final middle = (points[i] + points[i + 1]) / 2;
      path.quadraticBezierTo(points[i].dx, points[i].dy, middle.dx, middle.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    canvas.drawPath(path, paint);
  }
}
