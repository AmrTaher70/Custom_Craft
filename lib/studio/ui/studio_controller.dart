import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/alignment.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/cluster.dart';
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

  /// While something moves, a print that takes longer than this falls behind
  /// the finger, so the next ones get smaller.
  static const _slowPaint = Duration(milliseconds: 45);
  static const _smallestPrint = 512;
  int _movingSize = _movingPrint;

  /// For large pictures. Too much for a phone to paint again and again.
  static const _picturePrint = 4096;

  late final pictures = ElementPictures((file) async => model.image(file)!);
  late final Catalog catalog;
  late final StudioProduct product;

  /// The shape of the design's style.
  late Garment garment;
  late PrintPainter _painter;
  Garment? _shownGarment;

  bool _hasProduct = false;

  /// Whether [catalog] and [product] are known. The options can be shown then,
  /// before the 3D model is ready.
  bool get hasProduct => _hasProduct;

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
      if (_isDisposed) return;
      product = catalog.product(model.design.productId);
      _hasProduct = true;
      notifyListeners();
      // Another style can already be chosen while this one is loading.
      late ProductStyle style;
      do {
        style = this.style;
        _wear(await catalog.garment(style));
        if (_isDisposed) return;
      } while (style.id != this.style.id);
      // The model may have changed since the design was saved.
      if (model.design.modelVersion != style.modelVersion) {
        model.refit(style, _anchorsOnGarment());
      }
      await _paintOnce(isFinal: false);
      if (_isDisposed) return;
      renderer.setCamera(_camera);
      model.addListener(_designChanged);
      _isReady = true;
      // The sharp print, and what was changed since the first one.
      _paint();
    } catch (error, stack) {
      debugPrint('Could not open the studio: $error\n$stack');
      _error = error;
    }
    if (!_isDisposed) notifyListeners();
  }

  void _wear(Garment garment) {
    this.garment = garment;
    _painter = PrintPainter(garment, pictures);
    _maps.clear();
  }

  /// Where the elements belong on the garment that is worn now.
  List<Anchor> _anchorsOnGarment() =>
      [for (final e in model.design.elements) garment.adopt(e.anchor)];

  ProductStyle get style => product.style(model.design.style);

  String? _wantedStyle;

  /// The style that was chosen last. The product changes to it once its model
  /// has loaded.
  String get chosenStyle => _wantedStyle ?? style.id;

  /// Loads the models of the other styles, so that they are there when somebody
  /// chooses one.
  Future<void> prepareStyles() async {
    for (final style in product.styles) {
      // Reading a model takes a moment. Touches and frames go first.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (_isDisposed) return;
      try {
        await catalog.garment(style);
      } catch (error) {
        // Choosing the style tries again.
        debugPrint('Could not prepare ${style.model}: $error');
        return;
      }
    }
  }

  /// Changes the cut of the product. All elements stay where they are.
  Future<void> changeStyle(ProductStyle style) async {
    _wantedStyle = style.id;
    notifyListeners();
    final Garment garment;
    try {
      garment = await catalog.garment(style);
    } catch (error) {
      debugPrint('Could not load ${style.model}: $error');
      if (!_isDisposed && _wantedStyle == style.id) {
        _wantedStyle = null;
        notifyListeners();
      }
      return;
    }
    // Another one may have been chosen while this was loading.
    if (_isDisposed || _wantedStyle != style.id || style.id == this.style.id) {
      return;
    }
    _wear(garment);
    model.setStyle(style, _anchorsOnGarment());
  }

  void undo() => goTo(model.history.current - 1);
  void redo() => goTo(model.history.current + 1);

  /// Shows the design as it was at [step] of its history.
  Future<void> goTo(int step) async {
    final history = model.history;
    if (_isMoving || step < 0 || step >= history.length) return;
    final style = product.style(history.steps[step].design.style);
    _wantedStyle = style.id;
    if (style.id != this.style.id) {
      final garment = await catalog.garment(style);
      if (_isDisposed || _wantedStyle != style.id) return;
      _wear(garment);
    }
    model.goTo(step);
  }

  bool _isMoving = false;

  /// True while something is being dragged. Prints are painted smaller then, to
  /// keep up with the finger.
  set isMoving(bool value) {
    if (value == _isMoving) return;
    _isMoving = value;
    model.history.isHeld = value;
    if (!value) _paint();
  }

  bool _isGridOn = false;
  bool get isGridOn => _isGridOn;
  set isGridOn(bool value) {
    _isGridOn = value;
    notifyListeners();
    _paint();
  }

  bool _isSnapping = true;
  bool get isSnapping => _isSnapping;
  set isSnapping(bool value) {
    _isSnapping = value;
    notifyListeners();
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
        // Another product shows sooner with a small print. The sharp one
        // follows at once.
        final isNew = _shownGarment != garment;
        await _paintOnce(isFinal: !_isMoving && !isNew);
        if (isNew) _paintAgain = true;
      } catch (error, stack) {
        debugPrint('Could not paint the design: $error\n$stack');
      }
      // Lets touches and the next frame in between two paints.
      await Future<void>.delayed(Duration.zero);
    }
    if (_isDisposed) return;
    pictures.keepOnly(model.design.elements);
    notifyListeners(); // Sizes of new pictures are known now.
  }

  Future<void> _paintOnce({required bool isFinal}) async {
    final watch = Stopwatch()..start();
    final design = _painted = model.design;
    final (garment, painter) = (this.garment, _painter);
    final fabric = product.fabric(design.fabric);
    final image = await painter.paint(
      design,
      size: _printSize(isFinal: isFinal),
      ink: await catalog.ink(fabric),
      inkMetres: fabric.tileMetres,
      hasGrid: _isGridOn && _pictureSize == null,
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
      if (!isFinal &&
          watch.elapsed > _slowPaint &&
          _movingSize > _smallestPrint) {
        _movingSize -= 256;
      }
    } finally {
      image.dispose();
    }
  }

  /// Where a low sheet starts, from the top of the page. Null without one.
  final ValueNotifier<double?> sheetTop = ValueNotifier(null);

  /// The size of the 3D view on the screen.
  Size viewportSize = Size.zero;

  StudioView get view =>
      StudioView(_camera, viewportSize, garment.min, garment.max);

  /// The topmost element at [point], or null.
  DesignElement? elementAt(Offset point) {
    final hit = garment.raycast(view.rayThrough(point));
    if (hit == null) return null;
    for (final element in model.design.elements.reversed) {
      if (element.visible && !element.locked && _covers(element, hit)) {
        return element;
      }
    }
    return null;
  }

  double heightOf(DesignElement element) =>
      element.width * pictures.aspectOf(element);

  final Map<(Anchor, double, double), ClothMap> _maps = {};

  /// How [element] lies on the cloth.
  ClothMap _mapOf(DesignElement element) {
    // Everything that is not moving stays the same for many frames.
    if (_maps.length > 40) _maps.clear();
    final key = (element.anchor, element.width, heightOf(element));
    return _maps[key] ??= ClothMap(garment, key.$1, key.$2, key.$3);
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
      garment.anchorOn(hit, turn: turn, radius: math.max(0.03, width * 0.45));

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

  List<Guide> _guides = const [];

  /// What the element that is being dragged is lined up with.
  List<Guide> get guides => _guides;

  /// Moves [cluster] to [anchor], or to a better place next to it.
  void moveTo(Cluster cluster, Anchor anchor, {double scale = 1}) {
    var guides = const <Guide>[];
    if (_isSnapping) {
      final moving = {for (final element in model.selection) element.id};
      (anchor, guides) = Snapping(
        garment: garment,
        others: [
          for (final element in model.design.elements)
            if (element.visible && !moving.contains(element.id)) element,
        ],
        isGridOn: _isGridOn,
      ).snap(anchor);
    }
    final elements = cluster.placed(anchor, scale: scale);
    if (elements == null) return;
    if (!listEquals(guides, _guides)) {
      _guides = guides;
      notifyListeners();
    }
    model.updateAll(elements);
  }

  /// Turns [cluster] by [turn] where it is.
  void turnTo(Cluster cluster, double turn, {double scale = 1}) {
    final anchor = cluster.lead.anchor.turned(turn);
    final elements = cluster.placed(
      _isSnapping
          ? anchor.turned(Snapping.snapTurn(anchor.turn) - anchor.turn)
          : anchor,
      scale: scale,
    );
    if (elements != null) model.updateAll(elements);
  }

  void clearGuides() {
    if (_guides.isEmpty) return;
    _guides = const [];
    notifyListeners();
  }

  /// What is selected, as one thing.
  Cluster? get cluster {
    final lead = model.selected;
    return lead == null ? null : Cluster(garment, lead, model.selection);
  }

  void scaleSelection(double by) {
    final cluster = this.cluster;
    final elements = cluster?.placed(cluster.lead.anchor, scale: by);
    if (elements != null) model.updateAll(elements);
  }

  void turnSelection(double by) {
    final cluster = this.cluster;
    final elements = cluster?.placed(cluster.lead.anchor.turned(by));
    if (elements != null) model.updateAll(elements);
  }

  void duplicateSelection() {
    // The copy of the touched element comes last, which selects it.
    final lead = model.selected!;
    final elements = model.selection;
    final (right, up) = lead.anchor.axes;
    final offset = (right - up) * math.min(0.04, lead.width / 3);
    model.duplicate(elements, [
      for (final element in elements) garment.nearest(element.anchor, offset),
    ]);
  }

  /// Lines up the selection. See [align].
  void alignSelection(AlignTo to) => model.updateAll(
        align(garment, model.selection, to, heightOf: heightOf),
      );

  /// [guide] on the screen, as pairs of points.
  List<Offset> lineOf(Guide guide) {
    final view = this.view;
    final part = garment.printableParts[garment.partIndexOf(guide.part)];
    final points = <Offset>[];
    cutPart(part, guide.axis, guide.value, (triangle, ends) {
      final hit = [
        for (final (a, b, share) in ends) _between(part, a, b, share),
      ];
      final towards = view.position - hit.first.$1;
      if (towards.dot(hit.first.$2) <= 0) return;
      final places = [for (final (position, _) in hit) view.project(position)];
      if (places case [final from?, final to?]) points.addAll([from, to]);
    });
    return points;
  }

  static (Vector3, Vector3) _between(
    GarmentPart part,
    int a,
    int b,
    double share,
  ) {
    Vector3 mix(Float32List values) => Vector3(
          values[a * 3] + (values[b * 3] - values[a * 3]) * share,
          values[a * 3 + 1] + (values[b * 3 + 1] - values[a * 3 + 1]) * share,
          values[a * 3 + 2] + (values[b * 3 + 2] - values[a * 3 + 2]) * share,
        );
    return (mix(part.positions), mix(part.normals));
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
        cloth[i]?.position ?? anchor.position + right * x + up * y,
      );
      if (point == null) return null;
      points.add(point);
    }
    return ElementFrame(points, points[steps * 2]);
  }

  /// A picture for the list of saved designs, from the side with most prints.
  Future<Uint8List> takePicture() async {
    final front = model.design.elements
        .where((element) => element.anchor.normal.z >= 0)
        .length;
    final isBack = front * 2 < model.design.elements.length;
    late Uint8List picture;
    await takePictures(
      [StudioCamera(yaw: isBack ? math.pi : 0)],
      const Size(1029, 1221), // The size of pictures from the 2D editor.
      (image) async {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        picture = data!.buffer.asUint8List();
      },
    );
    return picture;
  }

  Future<void> _taking = Future.value();

  /// Calls [use] with what each of the [cameras] sees, on a see-through
  /// background. Large pictures get a print with more detail.
  Future<void> takePictures(
    List<StudioCamera> cameras,
    Size size,
    Future<void> Function(ui.Image image) use,
  ) {
    // One after the other, because each may need a print of its own.
    final taking = _taking.then((_) => _takePictures(cameras, size, use));
    _taking = taking.catchError((_) {});
    return taking;
  }

  Future<void> _takePictures(
    List<StudioCamera> cameras,
    Size size,
    Future<void> Function(ui.Image image) use,
  ) async {
    final needsPrint = _isGridOn || size.longestSide > _movingPrint * 1.5;
    if (needsPrint) {
      _pictureSize = size;
      _paint();
    }
    try {
      await settled;
      for (final camera in cameras) {
        final image = await renderer.capture(camera, size);
        try {
          await use(image);
        } finally {
          image.dispose();
        }
      }
    } finally {
      if (needsPrint) {
        _pictureSize = null;
        if (!_isDisposed) _paint();
      }
    }
  }

  /// The size of the pictures that are being taken. They never show the grid.
  Size? _pictureSize;

  int _printSize({required bool isFinal}) {
    if ((_pictureSize?.longestSide ?? 0) > _movingPrint * 1.5) {
      return _picturePrint;
    }
    return isFinal ? _finalPrint : _movingSize;
  }

  @override
  void dispose() {
    _isDisposed = true;
    model.removeListener(_designChanged);
    pictures.dispose();
    sheetTop.dispose();
    renderer.dispose();
    super.dispose();
  }
}
