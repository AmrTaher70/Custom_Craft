import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/cluster.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// The product, and everything that can be done to it by touch.
///
/// One finger on the selected element moves it, anywhere else it turns the
/// product. Two fingers on the selected element resize and turn it, anywhere
/// else they zoom and move the view.
class StudioViewport extends StatefulWidget {
  const StudioViewport({super.key, required this.studio});

  final StudioController studio;

  @override
  State<StudioViewport> createState() => _StudioViewportState();
}

enum _Drag { orbit, zoom, move, transform, handle }

class _StudioViewportState extends State<StudioViewport> {
  static const _handleReach = 26.0;
  static const _radiansPerPixel = 0.0095;

  StudioController get _studio => widget.studio;

  /// Where each finger is now, and where the last one came down. Gestures only
  /// start after a few pixels, which is too late to know what was touched.
  final Map<int, Offset> _fingers = {};
  Offset _touched = Offset.zero;

  _Drag? _drag;
  late Cluster _cluster;
  DesignElement get _element => _cluster.lead;
  late StudioCamera _camera;
  late Offset _from;

  void _start(ScaleStartDetails details) {
    final selected = _studio.model.selected;
    _camera = _studio.camera;
    _from = details.localFocalPoint;
    // A locked element can be selected from the layers, but not dragged.
    final movable = selected != null && selected.visible && !selected.locked
        ? selected
        : null;
    final selection = {
      for (final element in _studio.model.selection) element.id,
    };

    bool isOnSelected(Offset point) =>
        movable != null && selection.contains(_studio.elementAt(point)?.id);

    if (details.pointerCount > 1) {
      final both = _fingers.length > 1 && _fingers.values.every(isOnSelected);
      _drag = both ? _Drag.transform : _Drag.zoom;
    } else if (movable != null && _isOnHandle(movable, _touched)) {
      _drag = _Drag.handle;
    } else if (isOnSelected(_touched)) {
      _drag = _Drag.move;
      // Keeps the element from jumping to the middle of the finger.
      final centre = _studio.view.project(movable!.anchor.position);
      _from = _touched - (centre ?? _touched);
    } else {
      _drag = _Drag.orbit;
    }
    final isMoving = _drag != _Drag.orbit && _drag != _Drag.zoom;
    if (isMoving) _cluster = _studio.cluster!;
    _studio.isMoving = isMoving;
  }

  void _update(ScaleUpdateDetails details) {
    final point = details.localFocalPoint;
    switch (_drag) {
      case null:
        break;
      case _Drag.orbit:
        final moved = point - _from;
        _studio.camera = _camera.copyWith(
          yaw: _camera.yaw - moved.dx * _radiansPerPixel,
          pitch: _camera.pitch + moved.dy * _radiansPerPixel,
        );
      case _Drag.zoom:
        final zoomed = _camera.copyWith(zoom: _camera.zoom * details.scale);
        final view = StudioView(
          zoomed,
          _studio.viewportSize,
          _studio.garment.min,
          _studio.garment.max,
        );
        _studio.camera = zoomed.copyWith(pan: view.panBy(point - _from));
      case _Drag.move:
        final anchor = _studio.anchorAt(
          point - _from,
          width: _element.width,
          turn: _element.anchor.turn,
        );
        if (anchor != null) _studio.moveTo(_cluster, anchor);
      case _Drag.transform:
        _studio.turnTo(_cluster, -details.rotation, scale: details.scale);
      case _Drag.handle:
        final centre = _studio.view.project(_element.anchor.position);
        if (centre == null) return;
        final (before, now) = (_touched - centre, point - centre);
        if (before.distance < 1) return;
        _studio.turnTo(
          _cluster,
          before.direction - now.direction,
          scale: now.distance / before.distance,
        );
    }
  }

  void _end(ScaleEndDetails _) {
    _drag = null;
    _studio
      ..isMoving = false
      ..clearGuides();
  }

  bool _isOnHandle(DesignElement element, Offset point) {
    final frame = _studio.frameOf(element);
    return frame != null && (frame.handle - point).distance < _handleReach;
  }

  void _tap(TapUpDetails details) =>
      _studio.model.select(_studio.elementAt(details.localPosition)?.id);

  void _signal(PointerSignalEvent event) {
    final factor = switch (event) {
      PointerScrollEvent(:final scrollDelta) =>
        math.exp(-scrollDelta.dy.clamp(-120, 120) * 0.0016),
      PointerScaleEvent(:final scale) => scale,
      _ => 1.0,
    };
    final camera = _studio.camera;
    _studio.camera = camera.copyWith(zoom: camera.zoom * factor);
  }

  void _pointerMoved(PointerMoveEvent event) {
    _fingers[event.pointer] = event.localPosition;
    if (event.buttons == kSecondaryMouseButton) {
      final view = _studio.view;
      _studio.camera = _studio.camera.copyWith(pan: view.panBy(event.delta));
    }
  }

  void _pointerGone(PointerEvent event) {
    _fingers.remove(event.pointer);
    // The finger that stays may go on with a new gesture.
    if (_fingers.length == 1) _touched = _fingers.values.single;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _studio.viewportSize = constraints.biggest;
        return Listener(
          onPointerDown: (event) =>
              _fingers[event.pointer] = _touched = event.localPosition,
          onPointerMove: _pointerMoved,
          onPointerUp: _pointerGone,
          onPointerCancel: _pointerGone,
          onPointerSignal: _signal,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _tap,
            onScaleStart: _start,
            onScaleUpdate: _update,
            onScaleEnd: _end,
            child: Semantics(
              label: '3D view of the ${_studio.product.name}',
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _studio.renderer.build(context),
                  ListenableBuilder(
                    listenable: Listenable.merge([_studio, _studio.model]),
                    builder: (_, __) {
                      final model = _studio.model;
                      final selected = model.selected;
                      return CustomPaint(
                        painter: _FramePainter(
                          frame: selected == null || !selected.visible
                              ? null
                              : _studio.frameOf(selected),
                          hasHandle: !(selected?.locked ?? true),
                          others: [
                            for (final element in model.selection)
                              if (element.id != selected?.id)
                                if (_studio.frameOf(element) case final frame?)
                                  frame.line,
                          ],
                          guides: [
                            for (final guide in _studio.guides)
                              _studio.lineOf(guide),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The frame around the selected element, with the handle that resizes it.
class _FramePainter extends CustomPainter {
  const _FramePainter({
    required this.frame,
    required this.hasHandle,
    required this.others,
    required this.guides,
  });

  final ElementFrame? frame;
  final bool hasHandle;

  /// The frames of the rest of the group.
  final List<List<Offset>> others;
  final List<List<Offset>> guides;

  @override
  void paint(Canvas canvas, Size size) {
    for (final guide in guides) {
      canvas.drawPoints(
        PointMode.lines,
        guide,
        Paint()
          ..color = AppColors.orange
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final other in others) {
      canvas.drawPath(
        Path()..addPolygon(other, true),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = AppColors.sky,
      );
    }
    final frame = this.frame;
    if (frame == null) return;
    final line = Path()..addPolygon(frame.line, true);
    // White under teal, to be seen on every product colour.
    for (final (color, width) in [
      (Colors.white, 4.0),
      (AppColors.primary, 2.0),
    ]) {
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width
          ..color = color,
      );
    }
    if (!hasHandle) return;
    final arrow = Path();
    for (final (dx, dy) in [(1.0, 1.0), (-1.0, -1.0)]) {
      arrow
        ..moveTo(0, 0)
        ..lineTo(5 * dx, 5 * dy)
        ..moveTo(0.5 * dx, 5 * dy)
        ..lineTo(5 * dx, 5 * dy)
        ..lineTo(5 * dx, 0.5 * dy);
    }
    canvas
      ..drawCircle(frame.handle, 13, Paint()..color = Colors.white)
      ..drawCircle(frame.handle, 11, Paint()..color = AppColors.primary)
      ..drawPath(
        arrow.shift(frame.handle),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(_FramePainter old) => true;
}
