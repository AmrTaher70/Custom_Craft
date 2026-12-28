import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/services/ai_service.dart';
import 'package:custom_craft/studio/surface/background_remover.dart';
import 'package:custom_craft/studio/ui/tool_sheet.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Cuts out what stands in front of a background. A plain one is found on this
/// device. For others, the user can send the photo to the AI.
class BackgroundSheet extends StatefulWidget {
  const BackgroundSheet({super.key, required this.photo, required this.onDone});

  final Uint8List photo;

  /// Gets the new photo as a PNG.
  final ValueChanged<Uint8List> onDone;

  @override
  State<BackgroundSheet> createState() => _BackgroundSheetState();
}

class _BackgroundSheetState extends State<BackgroundSheet> {
  static const _longestSide = 1600;

  BackgroundRemover? _remover;
  ui.Image? _result;
  double _tolerance = 0.14;
  bool _isInsideToo = false;
  bool _hasFailed = false;
  bool _isBusy = false;
  bool _isOutdated = false;

  /// The answer of the AI, shown instead of [_result].
  ui.Image? _aiResult;
  Uint8List? _aiPhoto;
  bool _isAskingAi = false;

  Future<void> _askAi() async {
    setState(() => _isAskingAi = true);
    try {
      final photo = await context.read<AiService>().cutOut(widget.photo);
      final codec = await ui.instantiateImageCodec(photo);
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        _aiPhoto = photo;
        _aiResult = image;
      });
    } on AiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (error) {
      debugPrint('Could not show the answer of the AI: $error');
      if (mounted) showMessage(context, 'The AI could not read this photo');
    }
    if (mounted) setState(() => _isAskingAi = false);
  }

  void _undoAi() {
    final image = _aiResult;
    setState(() {
      _aiResult = null;
      _aiPhoto = null;
    });
    image?.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _result?.dispose();
    _aiResult?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(widget.photo);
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
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      _remover = BackgroundRemover(
        data!.buffer.asUint8List(),
        image.width,
        image.height,
      );
      image.dispose();
      await _update();
    } catch (error) {
      debugPrint('Could not open the photo: $error');
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  /// One at a time, always ending with the newest settings.
  Future<void> _update() async {
    final remover = _remover;
    _isOutdated = true;
    if (remover == null || _isBusy) return;
    _isBusy = true;
    while (_isOutdated && mounted) {
      _isOutdated = false;
      final pixels = remover.remove(
        tolerance: _tolerance,
        isInsideToo: _isInsideToo,
      );
      final image = await _imageOf(pixels, remover.width, remover.height);
      if (!mounted) {
        image.dispose();
        break;
      }
      final old = _result;
      setState(() => _result = image);
      old?.dispose();
    }
    _isBusy = false;
  }

  static Future<ui.Image> _imageOf(Uint8List rgba, int width, int height) {
    // The engine wants colours that are already multiplied by their alpha.
    for (var i = 0; i < rgba.length; i += 4) {
      final alpha = rgba[i + 3];
      if (alpha == 255) continue;
      for (var k = 0; k < 3; k++) {
        rgba[i + k] = rgba[i + k] * alpha ~/ 255;
      }
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  Future<void> _done() async {
    if (_aiPhoto case final photo?) {
      widget.onDone(photo);
      Navigator.pop(context);
      return;
    }
    final result = _result;
    if (result == null || _isBusy) return;
    final data = await result.toByteData(format: ui.ImageByteFormat.png);
    if (!mounted) return;
    widget.onDone(data!.buffer.asUint8List());
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final result = _aiResult ?? _result;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(
        title: 'Remove background',
        onDone: result == null || _isAskingAi ? null : _done,
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(Gaps.m),
              child: Center(
                child: result == null
                    ? (_hasFailed
                        ? const Text('Could not open the photo')
                        : const CircularProgressIndicator())
                    : AspectRatio(
                        aspectRatio: result.width / result.height,
                        child: CustomPaint(
                          painter: const _Checkerboard(),
                          child: RawImage(image: result, fit: BoxFit.fill),
                        ),
                      ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gaps.m, 0, Gaps.m, Gaps.m),
              child: _aiResult == null ? _settings() : _aiSettings(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _aiSettings() => Column(
        children: [
          const Text('Cut out by AI', style: AppTextStyles.label),
          TextButton(onPressed: _undoAi, child: const Text('Go back')),
        ],
      );

  Widget _settings() => Column(
        children: [
          if (context.read<AiService>().isSetUp) ...[
            OutlinedButton.icon(
              onPressed: _isAskingAi ? null : _askAi,
              icon: _isAskingAi
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_fix_high_outlined),
              label: const Text('Cut out with AI'),
            ),
            const SizedBox(height: Gaps.s),
            const Text(
              'For people and busy backgrounds. The photo is sent to '
              'our server for this and is not kept there.\n'
              'For a background of one color, use the settings below.',
              style: AppTextStyles.small,
              textAlign: TextAlign.center,
            ),
          ] else
            const Text(
              'Works best when the background has one color, such as '
              'a wall or a sheet of paper.',
              style: AppTextStyles.small,
              textAlign: TextAlign.center,
            ),
          LabeledSlider(
            label: 'Strength',
            value: _tolerance,
            min: 0.02,
            max: 0.5,
            onChanged: (value) {
              setState(() => _tolerance = value);
              _update();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Also inside the subject',
              style: AppTextStyles.label,
            ),
            value: _isInsideToo,
            onChanged: (value) {
              setState(() => _isInsideToo = value);
              _update();
            },
          ),
        ],
      );
}

/// The usual sign for "see-through".
class _Checkerboard extends CustomPainter {
  const _Checkerboard();

  @override
  void paint(Canvas canvas, Size size) {
    const step = 12.0;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(Colors.white, BlendMode.src);
    final grey = Paint()..color = const Color(0xffD5DDDE);
    for (var y = 0; y * step < size.height; y++) {
      for (var x = y % 2; x * step < size.width; x += 2) {
        canvas.drawRect(
          Rect.fromLTWH(x * step, y * step, step, step),
          grey,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Checkerboard old) => false;
}
