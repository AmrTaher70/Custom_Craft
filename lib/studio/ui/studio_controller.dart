import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:custom_craft/studio/surface/print_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

/// The line around an element, and its bottom right corner, on the screen.
class ElementFrame {
  const ElementFrame(this.line, this.handle);

  final List<Offset> line;
  final Offset handle;
}

/// Keeps the picture on the screen in step with the design: loads the product,
/// repaints the print when something changes, and moves the camera.
class StudioController extends ChangeNotifier {
  StudioController({
    required this.model,
    required this.renderer,
    required this.loadCatalog,
  });

  final StudioModel model;
  final ProductRenderer renderer;
  final Future<Catalog> Function() loadCatalog;

  static const _finalPrint = 2048;
  static const _movingPrint = 1024;

  late final pictures = ElementPictures((file) async => model.image(file)!);
  late final Catalog catalog;
  late final StudioProduct product;

  /// The shape of the design's style.
  late Garment garment;
  late PrintPainter _painter;
  Garment? _shownGarment;

  bool _isReady = false;
  bool get isReady => _isReady;

  Object? _error;

  /// Why the studio cannot open, such as a device without 3D.
  Object? get error => _error;

  StudioCamera _camera = const StudioCamera();
  StudioCamera get camera => _camera;
  set camera(StudioCamera camera) {
    _camera = camera;
    if (_isReady) renderer.setCamera(camera);
    notifyListeners();
  }

  bool _isDisposed = false;

  Future<void> load() async {
    try {
      catalog = await loadCatalog();
      product = catalog.product(model.design.productId);
      final style = product.style(model.design.style);
      _wear(await catalog.garment(style));
      if (_isDisposed) return;
      // The model may have changed since the design was saved.
      if (model.design.modelVersion != style.modelVersion) {
        final wasSaved = model.isSaved;
        _setStyle(style);
        if (wasSaved) model.markSaved();
      }
      await _paintOnce(isFinal: true);
      if (_isDisposed) return;
      renderer.setCamera(_camera);
      model.addListener(_designChanged);
      _isReady = true;
    } catch (error, stack) {
      debugPrint('Could not open the studio: $error\n$stack');
      _error = error;
    }
    if (!_isDisposed) notifyListeners();
  }

  void _wear(Garment garment) {
    this.garment = garment;
    _painter = PrintPainter(garment, pictures);
    _mappedFor = null;
  }

  void _setStyle(ProductStyle style) => model.setStyle(
        style,
        [for (final e in model.design.elements) garment.adopt(e.anchor)],
      );

  ProductStyle get style => product.style(model.design.style);

  String? _wantedStyle;

  /// Changes the cut of the product. All elements stay where they are.
  Future<void> changeStyle(ProductStyle style) async {
    _wantedStyle = style.id;
    final garment = await catalog.garment(style);
    // Another one may have been chosen while this was loading.
    if (_isDisposed || _wantedStyle != style.id || style.id == this.style.id) {
      return;
    }
    _wear(garment);
    _setStyle(style);
  }

  bool _isMoving = false;

  /// True while something is being dragged. Prints are painted smaller then, to
  /// keep up with the finger.
  set isMoving(bool value) {
    if (value == _isMoving) return;
    _isMoving = value;
    if (!value) _paint();
  }

  DesignDocument? _painted;
  String? _shownFabric;
  Color? _shownColor;

  void _designChanged() {
    if (!identical(model.design, _painted)) _paint();
  }

  Future<void>? _painting;
  bool _paintAgain = false;

  /// Finishes when the newest design is on the product.
  Future<void> get settled async {
    while (_painting != null) {
      await _painting;
    }
  }

  // One paint at a time. Changes that arrive meanwhile become a single repaint.
  void _paint() {
    _paintAgain = true;
    _painting ??= _paintAll().whenComplete(() => _painting = null);
  }

  Future<void> _paintAll() async {
    while (_paintAgain && !_isDisposed) {
      _paintAgain = false;
      try {
        await _paintOnce(isFinal: !_isMoving);
      } catch (error, stack) {
        debugPrint('Could not paint the design: $error\n$stack');
      }
      // Lets touches and the next frame in between two paints.
      await Future<void>.delayed(Duration.zero);
    }
    if (_isDisposed) return;
    pictures.keepOnly([for (final e in model.design.elements) e.content]);
    notifyListeners(); // Sizes of new pictures are known now.
  }

  Future<void> _paintOnce({required bool isFinal}) async {
    final design = _painted = model.design;
    final (garment, painter) = (this.garment, _painter);
    final fabric = product.fabric(design.fabric);
    final image = await painter.paint(
      design,
      size: isFinal ? _finalPrint : _movingPrint,
      ink: await _inkOf(fabric),
      inkMetres: fabric.tileMetres,
    );
    try {
      if (_isDisposed) return;
      if (_shownGarment != garment) {
        await renderer.load(garment);
        if (_isDisposed) return;
        _shownGarment = garment;
        _shownFabric = null; // Its threads depend on the size of the pieces.
      }
      if (_shownFabric != fabric.id || _shownColor != design.color) {
        await renderer.setFabric(fabric, catalog.rib, design.color);
        _shownFabric = fabric.id;
        _shownColor = design.color;
      }
      if (!_isDisposed) await renderer.setPrint(image, isFinal: isFinal);
    } finally {
      image.dispose();
    }
  }

  final Map<String, Future<ui.Image>> _inks = {};

  Future<ui.Image> _inkOf(Fabric fabric) => _inks[fabric.id] ??= () async {
        final data = await rootBundle.load(fabric.printMap);
        final codec =
            await ui.instantiateImageCodec(Uint8List.sublistView(data));
        final image = (await codec.getNextFrame()).image;
        codec.dispose();
        return image;
      }();

  /// The size of the 3D view on the screen.
  Size viewportSize = Size.zero;

  StudioView get view =>
      StudioView(_camera, viewportSize, garment.min, garment.max);

  /// The topmost element at [point], or null.
  DesignElement? elementAt(Offset point) {
    final hit = garment.raycast(view.rayThrough(point));
    if (hit == null) return null;
    for (final element in model.design.elements.reversed) {
      if (element.visible && _covers(element, hit)) return element;
    }
    return null;
  }

  double heightOf(DesignElement element) =>
      element.width * pictures.aspectOf(element.content);

  (Anchor, double, double)? _mappedFor;
  ClothMap? _map;

  /// How [element] lies on the cloth. Remembers the last one asked for.
  ClothMap _mapOf(DesignElement element) {
    final key = (element.anchor, element.width, heightOf(element));
    if (key != _mappedFor) {
      _mappedFor = key;
      _map = ClothMap(garment, key.$1, key.$2, key.$3);
    }
    return _map!;
  }

  bool _covers(DesignElement element, SurfaceHit hit) {
    // Saves work for the elements that are nowhere near.
    final (width, height) = (element.width, heightOf(element));
    final reach = math.sqrt(width * width + height * height) / 2 + _margin;
    if (hit.position.distanceTo(element.anchor.position) > reach) return false;
    final place = _mapOf(element).locate(hit);
    return place != null &&
        place.$1.abs() < width / 2 + _margin &&
        place.$2.abs() < height / 2 + _margin;
  }

  /// A small element still needs a target that a finger can hit.
  static const _margin = 0.006;

  /// The place on the product at [point] of the view, turned by [turn].
  Anchor? anchorAt(Offset point, {double width = 0, double turn = 0}) {
    final hit = garment.raycast(view.rayThrough(point));
    return hit == null ? null : _anchorOn(hit, width: width, turn: turn);
  }

  Anchor _anchorOn(SurfaceHit hit, {required double width, double turn = 0}) =>
      Anchor(
        part: hit.part.name,
        position: hit.position,
        normal: garment.smoothNormal(hit, math.max(0.03, width * 0.45)),
        turn: turn,
      );

  /// Where a new element goes: chest height on the side that the user looks
  /// at, or the middle of the view after zooming in.
  Anchor anchorForNew(double width) {
    final isFront = math.cos(_camera.yaw) > 0;
    final chest = Vector3(
      isFront ? style.chestSide : 0,
      style.chestHeight,
      0,
    );
    final front = StudioView(
      const StudioCamera(),
      viewportSize,
      garment.min,
      garment.max,
    );
    final middle = view.rayThrough(viewportSize.center(Offset.zero));
    final hit = (_camera.zoom < 1.3 ? null : garment.raycast(middle)) ??
        garment.raycast(view.rayTo(chest)) ??
        garment.raycast(front.rayTo(chest))!;
    return _anchorOn(hit, width: width);
  }

  /// The frame of [element] on the screen, running along the cloth. Null when
  /// it is on a side of the product that cannot be seen.
  ElementFrame? frameOf(DesignElement element) {
    final view = this.view;
    final anchor = element.anchor;
    final toCamera = view.position - anchor.position;
    if (toCamera.normalized().dot(anchor.normal) < 0.1) return null;
    final (w, h) = (element.width / 2, heightOf(element) / 2);
    const steps = 10;
    final places = [
      for (final ((ax, ay), (bx, by)) in [
        ((-w, h), (w, h)),
        ((w, h), (w, -h)),
        ((w, -h), (-w, -h)),
        ((-w, -h), (-w, h)),
      ])
        for (var i = 0; i < steps; i++)
          (ax + (bx - ax) * i / steps, ay + (by - ay) * i / steps),
    ];
    final cloth = _mapOf(element).pointsAt(places);
    final (right, up) = anchor.axes;
    final points = <Offset>[];
    for (final (i, (x, y)) in places.indexed) {
      // Past the edge of the cloth the frame goes on straight.
      final point = view.project(
        cloth[i] ?? anchor.position + right * x + up * y,
      );
      if (point == null) return null;
      points.add(point);
    }
    return ElementFrame(points, points[steps * 2]);
  }

  /// A picture for the list of saved designs, from the side with most prints.
  Future<Uint8List> takePicture() async {
    await settled;
    final front = model.design.elements
        .where((element) => element.anchor.normal.z >= 0)
        .length;
    final isBack = front * 2 < model.design.elements.length;
    final image = await renderer.capture(
      StudioCamera(yaw: isBack ? math.pi : 0),
      const Size(1029, 1221), // The size of pictures from the 2D editor.
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  @override
  void dispose() {
    _isDisposed = true;
    model.removeListener(_designChanged);
    pictures.dispose();
    renderer.dispose();
    super.dispose();
  }
}
