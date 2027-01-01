import 'dart:math' as math;
import 'dart:typed_data';

import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Shows a finished design in 3D, seen by [camera]. Until the model is there,
/// and on devices without 3D, the saved picture takes its place.
class DesignStage extends StatefulWidget {
  const DesignStage({
    super.key,
    required this.design,
    required this.camera,
    this.onTurn,
    this.onReady,
    this.canZoom = false,
    this.pictureInsets = EdgeInsets.zero,
  });

  final DesignSubject design;
  final ValueNotifier<StudioCamera> camera;

  /// Called when somebody starts to turn the product by hand. Null when nobody
  /// may.
  final VoidCallback? onTurn;

  /// Called when the 3D model can be seen.
  final VoidCallback? onReady;

  /// Whether two fingers or the wheel bring it closer. Not on pages that
  /// scroll.
  final bool canZoom;

  /// Kept free around the picture that stands in for the model.
  final EdgeInsets pictureInsets;

  @override
  State<DesignStage> createState() => _DesignStageState();
}

class _DesignStageState extends State<DesignStage> {
  final _model = StudioModel();
  StudioController? _studio;
  bool _isShown = false;

  @override
  void initState() {
    super.initState();
    widget.camera.addListener(_look);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Under another page the model would only fill the memory.
    final isShown = TickerMode.valuesOf(context).enabled;
    if (isShown == _isShown) return;
    _isShown = isShown;
    isShown ? _load() : _unload();
  }

  Future<void> _load() async {
    final document = widget.design.document;
    if (document == null) return;
    final create = context.read<ProductRenderer Function()>();
    final Map<String, Uint8List> photos;
    try {
      photos = await widget.design.loadPhotos?.call() ?? const {};
    } catch (error) {
      debugPrint('Could not load the photos: $error');
      return;
    }
    // Without its photos the picture is the better view of the design.
    final isWhole = document.imageFiles.every(photos.containsKey);
    if (!mounted || !_isShown || _studio != null || !isWhole) return;
    final studio = _studio = StudioController(
      model: _model,
      renderer: create(),
      loadCatalog: () async {
        _model.open(document, photos);
        return Catalog.current;
      },
    );
    studio.camera = widget.camera.value;
    await studio.load();
    if (!mounted || _studio != studio) return;
    setState(() {});
    if (studio.isReady) widget.onReady?.call();
  }

  void _unload() {
    _studio?.dispose();
    _studio = null;
  }

  void _look() {
    if (_studio case final studio? when studio.isReady) {
      studio.camera = widget.camera.value;
    }
  }

  @override
  void dispose() {
    widget.camera.removeListener(_look);
    _unload();
    _model.dispose();
    super.dispose();
  }

  void _turn(double dx, [double dy = 0]) {
    final camera = widget.camera.value;
    widget.camera.value = camera.copyWith(
      yaw: camera.yaw - dx * 0.011 / camera.zoom,
      pitch: camera.pitch + dy * 0.008 / camera.zoom,
    );
  }

  double _startZoom = 1;

  void _zoomBy(double times) {
    widget.onTurn?.call();
    final camera = widget.camera.value;
    widget.camera.value =
        camera.copyWith(zoom: (camera.zoom * times).clamp(1, 5));
  }

  @override
  Widget build(BuildContext context) {
    final studio = _studio;
    final isReady = studio?.isReady ?? false;
    final canTurn = widget.onTurn != null && isReady;
    final view = Stack(
      fit: StackFit.expand,
      children: [
        // Stays below for the first frame of the model.
        AnimatedOpacity(
          opacity: isReady ? 0 : 1,
          duration: Duration(milliseconds: isReady ? 260 : 0),
          child: ValueListenableBuilder(
            valueListenable: widget.camera,
            builder: (_, camera, picture) => Transform.scale(
              scale: widget.canZoom ? camera.zoom : 1,
              child: picture,
            ),
            child: Padding(
              padding: widget.pictureInsets,
              child: Image.memory(
                widget.design.image,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        if (isReady) studio!.renderer.build(context),
      ],
    );
    return Semantics(
      image: true,
      label: 'Your design',
      child: widget.canZoom
          ? Listener(
              onPointerSignal: (signal) {
                if (signal is PointerScrollEvent) {
                  _zoomBy(math.exp(-signal.scrollDelta.dy / 500));
                }
              },
              child: GestureDetector(
                onScaleStart: (_) {
                  widget.onTurn?.call();
                  _startZoom = widget.camera.value.zoom;
                },
                onScaleUpdate: (move) {
                  if (move.pointerCount > 1) {
                    _zoomBy(_startZoom * move.scale / widget.camera.value.zoom);
                  } else if (isReady) {
                    _turn(move.focalPointDelta.dx, move.focalPointDelta.dy);
                  }
                },
                child: view,
              ),
            )
          // Only sideways, so that pages still scroll under the finger.
          : GestureDetector(
              onHorizontalDragStart: canTurn ? (_) => widget.onTurn!() : null,
              onHorizontalDragUpdate:
                  canTurn ? (drag) => _turn(drag.delta.dx) : null,
              child: view,
            ),
    );
  }
}
