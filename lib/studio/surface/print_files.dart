import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/effect_painter.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/painting.dart';

/// One element on the flat piece of an area.
class _Layer {
  const _Layer(this.element, this.middle, this.turn, this.size, this.slant);

  final DesignElement element;

  /// On the flat piece, in metres, x to the right and y down.
  final Offset middle;

  /// Clockwise, in radians.
  final double turn;

  /// With its border and shadow, in metres.
  final Size size;

  /// How far the piece itself is turned under the element.
  final double slant;
}

/// Something that a print shop or the user should know about a file.
enum PrintNote {
  seam('It reaches over a seam. Few shops can print across one.'),
  pocket('It reaches over a pocket. The shop may have to move it.'),
  edge('A part lies past the edge of the cloth and would be cut off.'),
  soft('It has see-through parts or a soft shadow. With some ways of '
      'printing these get a hard edge or a white base.');

  const PrintNote(this.text);

  final String text;
}

/// A photo in a print, and how many pixels it has.
class PrintPhoto {
  const PrintPhoto(this.name, this.pixelsPerMetre);

  final String name;

  /// At the size that the design has on the 3D model.
  final double pixelsPerMetre;
}

/// All that is printed on one piece of the product, as one flat picture.
class PrintArea {
  const PrintArea._({
    required this.part,
    required this.label,
    required this.bounds,
    required this.notes,
    required this.photos,
    required this.outline,
    required this.slant,
    required this.anchor,
    required List<_Layer> layers,
  }) : _layers = layers;

  final String part;

  /// Such as "Front" or "Left sleeve".
  final String label;

  /// What is printed, in metres on the 3D model and in the picture's own
  /// upright direction. Only its size means something outside.
  final Rect bounds;
  final List<PrintNote> notes;
  final List<PrintPhoto> photos;

  /// The edge of the cloth, as pairs of points on the flat piece.
  final Float32List outline;

  /// How far the flat piece is turned against the picture.
  final double slant;

  /// Where its largest print sits on the 3D model.
  final Anchor anchor;
  final List<_Layer> _layers;
}

/// Turns a design into flat pictures without the product, for a print shop.
///
/// It works from the editable design and not from a picture of the 3D model, so
/// nothing is bent or shaded, and everything is as sharp as its source.
class PrintFiles {
  PrintFiles._(this.design, this.areas, this._loadFile);

  final DesignDocument design;

  /// Nothing is printed on the others.
  final List<PrintArea> areas;
  final Future<Uint8List> Function(String file) _loadFile;

  /// Devices cannot make larger pictures reliably.
  static const mostPixels = 4096;

  /// Pieces are straightened when they are turned by less than this against the
  /// print, which comes from the folds of the cloth.
  static const _straight = 0.12;

  static Future<PrintFiles> of(
    DesignDocument design,
    Garment garment,
    Future<Uint8List> Function(String file) loadFile,
  ) async {
    final pictures = ElementPictures(loadFile, longestSide: 1024);
    final areas = <PrintArea>[];
    try {
      final byPart = <int, List<_Found>>{};
      for (final element in design.elements) {
        if (!element.visible) continue;
        final found = await _find(element, garment, pictures);
        if (found != null) (byPart[found.part] ??= []).add(found);
      }
      final parts = byPart.keys.toList()..sort();
      for (final part in parts) {
        final area =
            await _area(part, byPart[part]!, garment, pictures, loadFile);
        if (area != null) areas.add(area);
      }
    } finally {
      pictures.dispose();
    }
    return PrintFiles._(design, areas, loadFile);
  }

  static Future<_Found?> _find(
    DesignElement element,
    Garment garment,
    ElementPictures pictures,
  ) async {
    final PrintPicture(:image, :spread) = await pictures.pictureOf(element);
    final width = element.width * spread;
    final size = Size(width, width * image.height / image.width);
    final map = ClothMap(garment, element.anchor, size.width, size.height);
    // What is on a pocket belongs to the piece behind it.
    final own = garment.partIndexOf(element.anchor.part);
    final base = garment.partIndexOf(
      garment.overlays[element.anchor.part] ?? element.anchor.part,
    );
    final part = map.placeOn(base) == null ? own : base;
    final place = map.placeOn(part);
    if (place == null) return null;
    final overlays = {
      for (final MapEntry(key: top, value: under) in garment.overlays.entries)
        if (garment.partIndexOf(under) == part) garment.partIndexOf(top),
    };
    final touched = map.touchedParts..remove(part);
    final (w, h) = (size.width * 0.46, size.height * 0.46);
    final isCut = map.pointsAt([
      for (final x in [-w, 0.0, w])
        for (final y in [-h, 0.0, h]) (x, y),
    ]).contains(null);
    return _Found(
      part: part,
      layer: _Layer(
        element,
        Offset(place.x, -place.y),
        -element.anchor.turn,
        size,
        -place.turn + element.anchor.turn,
      ),
      outline: map.outlineOf(part),
      notes: {
        if (touched.difference(overlays).isNotEmpty) PrintNote.seam,
        if (touched.intersection(overlays).isNotEmpty) PrintNote.pocket,
        if (isCut) PrintNote.edge,
        if (element.opacity < 1 || element.effects.shadow != null)
          PrintNote.soft,
      },
    );
  }

  static Future<PrintArea?> _area(
    int part,
    List<_Found> found,
    Garment garment,
    ElementPictures pictures,
    Future<Uint8List> Function(String file) loadFile,
  ) async {
    // The largest print decides which way is up.
    final main = found.map((one) => one.layer).reduce(
          (a, b) => b.size.longestSide > a.size.longestSide ? b : a,
        );
    final layers = [
      for (final _Found(:layer) in found)
        _Layer(
          layer.element,
          _rotate(layer.middle, -main.slant),
          // Small differences come from folds and would look like mistakes.
          layer.turn + _ifLarge(_around(layer.slant - main.slant)),
          layer.size,
          layer.slant,
        ),
    ];
    final bounds = await _inked(layers, pictures);
    if (bounds == null) return null;
    final name = garment.printableParts[part].name;
    return PrintArea._(
      part: name,
      label: areaLabel(name),
      bounds: bounds,
      layers: layers,
      slant: main.slant,
      anchor: main.element.anchor,
      outline: found.first.outline,
      notes: [
        for (final note in PrintNote.values)
          if (found.any((one) => one.notes.contains(note))) note,
      ],
      photos: [
        for (final layer in layers)
          if (layer.element.content case ImageContent(:final file))
            await _photo(layer.element, await loadFile(file)),
      ],
    );
  }

  static double _ifLarge(double turn) => turn.abs() < _straight ? 0 : turn;

  static double _around(double turn) =>
      math.atan2(math.sin(turn), math.cos(turn));

  static Offset _rotate(Offset point, double by) =>
      Offset.fromDirection(point.direction + by, point.distance);

  static Future<PrintPhoto> _photo(
      DesignElement element, Uint8List bytes) async {
    // Browsers do not tell the size of a photo before it is decoded.
    final codec = await ui.instantiateImageCodec(bytes);
    final photo = (await codec.getNextFrame()).image;
    codec.dispose();
    final size = sizeAfter(
      element.effects,
      Size(photo.width.toDouble(), photo.height.toDouble()),
    );
    photo.dispose();
    return PrintPhoto(element.name, size.width / element.width);
  }

  /// The part of the [layers] that is not see-through. Text has an empty edge,
  /// which would make the print look smaller than it says.
  static Future<Rect?> _inked(
    List<_Layer> layers,
    ElementPictures pictures,
  ) async {
    final whole = layers.map(_boxOf).reduce((a, b) => a.expandToInclude(b));
    const side = 1024.0;
    final scale = side / whole.longestSide;
    final image = await _draw(layers, whole, scale, pictures.pictureOf);
    final data = await image.toByteData();
    final (width, height) = (image.width, image.height);
    image.dispose();
    final alpha = data!.buffer.asUint8List();
    var (left, top, right, bottom) = (width, height, -1, -1);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (alpha[(y * width + x) * 4 + 3] < 4) continue;
        left = math.min(left, x);
        right = math.max(right, x);
        top = math.min(top, y);
        bottom = y;
      }
    }
    if (right < 0) return null;
    return Rect.fromLTRB(
      whole.left + math.max(0, left - 1) / scale,
      whole.top + math.max(0, top - 1) / scale,
      whole.left + math.min(width, right + 2) / scale,
      whole.top + math.min(height, bottom + 2) / scale,
    );
  }

  static Rect _boxOf(_Layer layer) {
    final (c, s) = (math.cos(layer.turn).abs(), math.sin(layer.turn).abs());
    final Size(:width, :height) = layer.size;
    return Rect.fromCenter(
      center: layer.middle,
      width: width * c + height * s,
      height: width * s + height * c,
    );
  }

  static Future<ui.Image> _draw(
    List<_Layer> layers,
    Rect bounds,
    double scale,
    Future<PrintPicture> Function(DesignElement element) pictureOf,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..translate(-bounds.left, -bounds.top);
    for (final layer in layers) {
      final PrintPicture(:image) = await pictureOf(layer.element);
      _paintLayer(canvas, layer, image);
    }
    final recording = recorder.endRecording();
    final image = await recording.toImage(
      math.max(1, (bounds.width * scale).round()),
      math.max(1, (bounds.height * scale).round()),
    );
    recording.dispose();
    return image;
  }

  static void _paintLayer(Canvas canvas, _Layer layer, ui.Image image) {
    canvas
      ..save()
      ..translate(layer.middle.dx, layer.middle.dy)
      ..rotate(layer.turn)
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromCenter(
          center: Offset.zero,
          width: layer.size.width,
          height: layer.size.height,
        ),
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, layer.element.opacity)
          ..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }

  /// The width of the picture of [area] in pixels, for a print that is [width]
  /// centimetres wide with [dpi] dots per inch, or less if that is too large.
  static Size pixelsFor(PrintArea area, double width, int dpi) {
    final wanted = width / 2.54 * dpi;
    final ratio = area.bounds.height / area.bounds.width;
    final scale = math.min(1, mostPixels / (wanted * math.max(1, ratio)));
    return Size(
      math.max(1, (wanted * scale).roundToDouble()),
      math.max(1, (wanted * scale * ratio).roundToDouble()),
    );
  }

  /// [area] on a see-through background.
  Future<ui.Image> draw(PrintArea area, double widthInPixels) async {
    final scale = widthInPixels / area.bounds.width;
    final stores = <ElementPictures>[];
    try {
      return await _draw(area._layers, area.bounds, scale, (element) {
        // Each at the size that it needs. Large ones would fill the memory.
        final layer =
            area._layers.firstWhere((layer) => layer.element == element);
        final side = (layer.size.longestSide * scale)
            .clamp(64.0, mostPixels.toDouble())
            .ceilToDouble();
        final Rect(:width, :height) = element.effects.crop;
        final whole = math.min(
          mostPixels.toDouble(),
          side / math.max(0.05, math.min(width, height)),
        );
        final store =
            ElementPictures(_loadFile, longestSide: side, drawnSide: whole);
        stores.add(store);
        return store.pictureOf(element);
      });
    } finally {
      for (final store in stores) {
        store.dispose();
      }
    }
  }

  /// Draws the flat piece with the print in its place. [picture] is from [draw].
  static void paintPlace(
    Canvas canvas,
    Rect space,
    PrintArea area,
    ui.Image picture,
    Color cloth,
  ) {
    final points = <Offset>[
      for (var i = 0; i < area.outline.length; i += 2)
        _rotate(Offset(area.outline[i], -area.outline[i + 1]), -area.slant),
    ];
    var box = Rect.fromPoints(points.first, points.first);
    for (final point in points) {
      box = box.expandToInclude(Rect.fromPoints(point, point));
    }
    final scale = math.min(space.width / box.width, space.height / box.height);
    canvas
      ..save()
      ..translate(space.center.dx, space.center.dy)
      ..scale(scale)
      ..translate(-box.center.dx, -box.center.dy)
      ..drawPoints(
        ui.PointMode.lines,
        points,
        Paint()
          ..color = const Color(0xff5F7276)
          ..strokeWidth = 2 / scale
          ..strokeCap = StrokeCap.round,
      )
      ..drawRect(area.bounds, Paint()..color = cloth)
      ..drawImageRect(
        picture,
        Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
        area.bounds,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }
}

class _Found {
  const _Found({
    required this.part,
    required this.layer,
    required this.outline,
    required this.notes,
  });

  final int part;
  final _Layer layer;
  final Float32List outline;
  final Set<PrintNote> notes;
}

/// What people call the piece [part] of a model. Left is the left of whoever
/// wears it.
String areaLabel(String part) {
  const names = {
    'sleeve': 'sleeve',
    'cuff': 'cuff',
    'leg': 'leg edge',
    'hood': 'side of the hood',
    'pocket': 'pocket',
  };
  if (part == 'strap_f') return 'Front handle';
  if (part == 'strap_b') return 'Back handle';
  if (part == 'waist') return 'Waistband';
  final [name, ...side] = part.split('_');
  final words = names[name] ?? name;
  return switch (side.firstOrNull) {
    'l' => 'Left $words',
    'r' => 'Right $words',
    _ => '${words[0].toUpperCase()}${words.substring(1)}',
  };
}

/// Writes into a PNG how large it is meant to be printed, so that programs of
/// print shops open it at the right size.
Uint8List pngForPrint(Uint8List png, double pixelsPerMetre) {
  final chunk = ByteData(21)
    ..setUint32(0, 9)
    ..setUint32(4, 0x70485973) // "pHYs"
    ..setUint32(8, pixelsPerMetre.round())
    ..setUint32(12, pixelsPerMetre.round())
    ..setUint8(16, 1); // For each metre.
  chunk.setUint32(17, _crc(chunk.buffer.asUint8List(4, 13)));
  // Right after the first chunk, which always has the same length.
  const header = 8 + 25;
  return Uint8List.fromList([
    ...png.take(header),
    ...chunk.buffer.asUint8List(),
    ...png.skip(header),
  ]);
}

int _crc(Uint8List bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc.isOdd ? (crc >>> 1) ^ 0xedb88320 : crc >>> 1;
    }
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}
