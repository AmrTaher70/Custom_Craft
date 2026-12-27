import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

/// Turns what an element shows into a picture that can be printed, and keeps
/// the pictures that are in use.
class ElementPictures {
  ElementPictures(this.loadFile, {AssetBundle? bundle})
      : _bundle = bundle ?? rootBundle;

  /// Finds the bytes of an [ImageContent].
  final Future<Uint8List> Function(String file) loadFile;
  final AssetBundle _bundle;

  final Map<String, Future<ui.Image>> _pictures = {};

  /// Sizes of finished pictures, so that touches need not wait for them.
  final Map<String, Size> _sizes = {};

  static const _fontSize = 160.0;
  static const _longestSide = 2048.0;

  Future<ui.Image> pictureOf(ElementContent content) {
    final key = _keyOf(content);
    return _pictures[key] ??= _draw(content).then(
      (image) {
        _sizes[key] = Size(image.width.toDouble(), image.height.toDouble());
        return image;
      },
      onError: (Object error, StackTrace stack) {
        _pictures.remove(key); // Try again next time.
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  /// Height divided by width. One until the picture is ready.
  double aspectOf(ElementContent content) {
    final size = _sizes[_keyOf(content)];
    return size == null ? 1 : size.height / size.width;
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

  /// Forgets the pictures that none of [contents] needs.
  void keepOnly(Iterable<ElementContent> contents) {
    final used = {for (final content in contents) _keyOf(content)};
    _pictures.removeWhere((key, picture) {
      if (used.contains(key)) return false;
      picture.then((image) => image.dispose(), onError: (_) {});
      _sizes.remove(key);
      return true;
    });
  }

  void dispose() => keepOnly(const []);

  static String _keyOf(ElementContent content) =>
      '${content.type} ${content.toJson()}';

  Future<ui.Image> _draw(ElementContent content) => switch (content) {
        TextContent() => _drawText(content),
        ImageContent(:final file) => _decode(file),
        PictureContent() => _drawPicture(content),
      };

  Future<ui.Image> _decode(String file) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(await loadFile(file));
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final scale = math.min(1, _longestSide / math.max(width, height));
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
    final picture = await _record(source.width, source.height, (canvas) {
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
    final style = GoogleFonts.getFont(content.font);
    await GoogleFonts.pendingFonts([style]);
    final text = _layOut(content);
    // Some letters reach outside of their line, so leave room around them.
    const margin = _fontSize * 0.15;
    final (width, height) = (text.width + margin * 2, text.height + margin * 2);
    final scale = math.min(1.0, _longestSide / math.max(width, height));
    final picture = await _record(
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
          style: GoogleFonts.getFont(
            content.font,
            fontSize: _fontSize,
            color: content.color,
          ),
        ),
        textAlign: content.align,
        textDirection: TextDirection.ltr,
      )..layout();

  static Future<ui.Image> _record(
    int width,
    int height,
    void Function(Canvas canvas) draw,
  ) async {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    return image;
  }
}
