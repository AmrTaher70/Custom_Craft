import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/studio/ui/tool_sheet.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

/// Gets the drawing, its width in metres, and how far its middle is from the
/// middle of the page, in metres to the right and down.
typedef DrawingDone = void Function(
  DrawingContent content,
  double width,
  Offset middle,
);

/// A page to draw on with a finger, a pen or the mouse.
class DrawSheet extends StatefulWidget {
  const DrawSheet({
    super.key,
    required this.color,
    required this.background,
    required this.onDone,
    required this.pageWidth,
    this.current,
    this.currentWidth = 0,
  });

  final Color color;
  final Color background;

  /// In metres on the product. A larger drawing makes the page larger.
  final double pageWidth;

  /// The drawing to go on with, and its width in metres.
  final DrawingContent? current;
  final double currentWidth;
  final DrawingDone onDone;

  @override
  State<DrawSheet> createState() => _DrawSheetState();
}

class _DrawSheetState extends State<DrawSheet> {
  static const _thinnest = 0.004;
  static const _thickest = 0.08;

  /// The points are shares of the page's width, from its middle.
  late final List<Stroke> _strokes = _fromCurrent();
  late Color _color = widget.color;
  double _width = 0.018;

  /// The page's width on the product, in metres. A drawing keeps its size.
  late final double _metres = switch (widget.current) {
    null => widget.pageWidth,
    final drawing => math.max(
        widget.pageWidth,
        widget.currentWidth * math.max(1, drawing.aspect) * 1.25,
      ),
  };

  List<Stroke> _fromCurrent() {
    final drawing = widget.current;
    if (drawing == null) return [];
    final scale = widget.currentWidth / _metres;
    final middle = Offset(0.5, drawing.aspect / 2);
    return [
      for (final stroke in drawing.strokes)
        _changed(stroke, (point) => (point - middle) * scale, scale),
    ];
  }

  static Stroke _changed(
    Stroke stroke,
    Offset Function(Offset point) move,
    double scale,
  ) =>
      Stroke(
        points: [for (final point in stroke.points) move(point)],
        color: stroke.color,
        width: stroke.width * scale,
      );

  void _add(Offset at, Size page, {required bool isNew}) {
    final point = Offset(
      (at.dx.clamp(0, page.width) - page.width / 2) / page.width,
      (at.dy.clamp(0, page.height) - page.height / 2) / page.width,
    );
    setState(() {
      if (isNew) {
        _strokes.add(Stroke(points: [point], color: _color, width: _width));
      } else if (_strokes.lastOrNull case final stroke?
          when (stroke.points.last - point).distance > 0.004) {
        stroke.points.add(point);
      }
    });
  }

  void _done() {
    if (_strokes.isNotEmpty) {
      var bounds = Rect.fromCircle(
        center: _strokes.first.points.first,
        radius: _strokes.first.width / 2,
      );
      for (final stroke in _strokes) {
        for (final point in stroke.points) {
          bounds = bounds.expandToInclude(
            Rect.fromCircle(center: point, radius: stroke.width / 2),
          );
        }
      }
      final scale = 1 / bounds.width;
      widget.onDone(
        DrawingContent(
          aspect: bounds.height / bounds.width,
          strokes: [
            for (final stroke in _strokes)
              _changed(
                stroke,
                (point) => (point - bounds.topLeft) * scale,
                scale,
              ),
          ],
        ),
        bounds.width * _metres,
        bounds.center * _metres,
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Draw', onDone: _done),
      body: Padding(
        padding: const EdgeInsets.all(Gaps.m),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ColoredBox(
                  color: widget.background,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final page = constraints.biggest;
                      return Semantics(
                        label: 'Drawing page',
                        // Takes the touch from the sheet, which would close
                        // when it is dragged down.
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanDown: (details) =>
                              _add(details.localPosition, page, isNew: true),
                          onPanUpdate: (details) =>
                              _add(details.localPosition, page, isNew: false),
                          child: CustomPaint(
                            size: page,
                            painter: _DrawingPainter(_strokes),
                            child: _strokes.isNotEmpty
                                ? null
                                : Center(
                                    child: ExcludeSemantics(
                                        child: Text(
                                      'Draw here',
                                      style: AppTextStyles.hint.copyWith(
                                        color: readableOn(widget.background),
                                      ),
                                    )),
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gaps.s),
            Row(
              children: [
                Expanded(
                  child: ColorPickerButton(
                    label: 'Color',
                    color: _color,
                    onChanged: (color) => setState(() => _color = color),
                  ),
                ),
                const SizedBox(width: Gaps.s),
                IconButton(
                  tooltip: 'Undo the last line',
                  icon: const Icon(Icons.undo),
                  onPressed: _strokes.isEmpty
                      ? null
                      : () => setState(_strokes.removeLast),
                ),
                IconButton(
                  tooltip: 'Clear the page',
                  icon: const Icon(Icons.layers_clear_outlined),
                  onPressed:
                      _strokes.isEmpty ? null : () => setState(_strokes.clear),
                ),
              ],
            ),
            SafeArea(
              top: false,
              child: LabeledSlider(
                label: 'Brush',
                value: _width,
                min: _thinnest,
                max: _thickest,
                text: '${(_width * _metres * 1000).toStringAsFixed(0)} mm',
                onChanged: (width) => setState(() => _width = width),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawingPainter extends CustomPainter {
  const _DrawingPainter(this.strokes);

  final List<Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width);
    paintStrokes(canvas, strokes);
  }

  // The list is the same one, with more in it.
  @override
  bool shouldRepaint(_DrawingPainter old) => true;
}
