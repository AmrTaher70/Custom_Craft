import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/model/effects.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Chooses the part of a photo that is kept.
class CropSheet extends StatefulWidget {
  const CropSheet({
    super.key,
    required this.photo,
    required this.crop,
    required this.onDone,
  });

  final Uint8List photo;

  /// In shares of the photo.
  final Rect crop;
  final ValueChanged<Rect> onDone;

  @override
  State<CropSheet> createState() => _CropSheetState();
}

class _CropSheetState extends State<CropSheet> {
  static const _smallest = 0.05;
  static const _shapes = <(String, double?)>[
    ('Free', null),
    ('1:1', 1),
    ('4:5', 4 / 5),
    ('3:4', 3 / 4),
    ('4:3', 4 / 3),
    ('16:9', 16 / 9),
  ];

  late Rect _crop = widget.crop;
  Size? _size;
  bool _hasFailed = false;

  /// Width divided by height, or null for any shape.
  double? _shape;

  /// The corner being dragged, as -1 or 1 to the sides, or null for all of it.
  (int, int)? _corner;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    try {
      final image = await decodeImageFromList(widget.photo);
      final size = Size(image.width.toDouble(), image.height.toDouble());
      image.dispose();
      if (mounted) setState(() => _size = size);
    } catch (error) {
      debugPrint('Could not open the photo: $error');
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  void _setShape(double? shape) {
    setState(() {
      _shape = shape;
      if (shape == null) return;
      // The largest one around the same middle.
      final ratio = shape * _size!.height / _size!.width;
      final width = math.min(1.0, ratio);
      final height = width / ratio;
      _crop = Rect.fromLTWH(
        (_crop.center.dx - width / 2).clamp(0.0, 1 - width),
        (_crop.center.dy - height / 2).clamp(0.0, 1 - height),
        width,
        height,
      );
    });
  }

  void _start(Offset at, Size area) {
    (int, int)? corner;
    var best = 36.0;
    for (final (x, y) in [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      final place = Offset(
        (x < 0 ? _crop.left : _crop.right) * area.width,
        (y < 0 ? _crop.top : _crop.bottom) * area.height,
      );
      final distance = (place - at).distance;
      if (distance < best) (best, corner) = (distance, (x, y));
    }
    _corner = corner;
  }

  void _drag(Offset by, Size area) {
    final (dx, dy) = (by.dx / area.width, by.dy / area.height);
    setState(() {
      final corner = _corner;
      if (corner == null) {
        _crop = _crop.translate(
          dx.clamp(-_crop.left, 1 - _crop.right).toDouble(),
          dy.clamp(-_crop.top, 1 - _crop.bottom).toDouble(),
        );
        return;
      }
      final (x, y) = corner;
      // The opposite corner stays.
      final fixed = Offset(
        x < 0 ? _crop.right : _crop.left,
        y < 0 ? _crop.bottom : _crop.top,
      );
      final most = Size(
        x < 0 ? fixed.dx : 1 - fixed.dx,
        y < 0 ? fixed.dy : 1 - fixed.dy,
      );
      double width = (_crop.width + dx * x)
          .clamp(math.min(_smallest, most.width), most.width);
      double height = (_crop.height + dy * y)
          .clamp(math.min(_smallest, most.height), most.height);
      if (_shape case final shape?) {
        final ratio = shape * _size!.height / _size!.width;
        width = math.min(math.max(width, height * ratio), most.width);
        height = width / ratio;
        if (height > most.height) {
          height = most.height;
          width = height * ratio;
        }
      }
      _crop = Rect.fromPoints(fixed, fixed + Offset(width * x, height * y));
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = _size;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(
        title: 'Crop',
        onDone: size == null
            ? null
            : () {
                widget.onDone(_crop);
                Navigator.pop(context);
              },
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(Gaps.l),
              child: Center(
                child: size == null
                    ? (_hasFailed
                        ? const Text('Could not open the photo')
                        : const CircularProgressIndicator())
                    : AspectRatio(
                        aspectRatio: size.width / size.height,
                        child: LayoutBuilder(builder: _editor),
                      ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Gaps.m),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final (label, shape) in _shapes)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(label),
                      selected: shape == _shape,
                      onSelected: size == null ? null : (_) => _setShape(shape),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.restart_alt),
                    label: const Text('Whole photo'),
                    onPressed: () => setState(() {
                      _shape = null;
                      _crop = Effects.fullPicture;
                    }),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editor(BuildContext context, BoxConstraints constraints) {
    final area = constraints.biggest;
    return Semantics(
      label: 'Photo with crop frame',
      child: GestureDetector(
        onPanDown: (details) => _start(details.localPosition, area),
        onPanUpdate: (details) => _drag(details.delta, area),
        child: CustomPaint(
          foregroundPainter: _CropPainter(_crop),
          child: Image.memory(widget.photo, fit: BoxFit.fill),
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.crop);

  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Rect.fromLTRB(
      crop.left * size.width,
      crop.top * size.height,
      crop.right * size.width,
      crop.bottom * size.height,
    );
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRect(frame),
        Paint()..color = Colors.black54,
      )
      ..drawRect(
        frame,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    for (final corner in [
      frame.topLeft,
      frame.topRight,
      frame.bottomLeft,
      frame.bottomRight,
    ]) {
      canvas
        ..drawCircle(corner, 11, Paint()..color = Colors.white)
        ..drawCircle(corner, 8, Paint()..color = AppColors.primary);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) => old.crop != crop;
}
