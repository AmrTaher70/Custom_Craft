import 'dart:convert';
import 'dart:ui' as ui;

import 'package:custom_craft/studio/library/shapes.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Something from the library that can be printed in one colour.
sealed class LibraryItem {
  const LibraryItem(this.id, this.name);

  /// What a saved design knows it by. Never change it.
  final String id;
  final String name;

  /// 'shape' or 'icon', as in [PictureContent.type].
  String get type;

  bool matches(String search) => name.toLowerCase().contains(search);
}

/// Drawn by the app itself.
class ShapeItem extends LibraryItem {
  const ShapeItem(super.id, super.name, this.draw);

  final ShapeDrawer draw;

  @override
  String get type => 'shape';
}

class IconItem extends LibraryItem {
  const IconItem(super.id, super.name, this._body);

  final String _body;

  @override
  String get type => 'icon';

  /// In black, 32 by 32.
  String get svg => '<svg xmlns="http://www.w3.org/2000/svg" '
      'viewBox="0 0 32 32">$_body</svg>';

  Future<ui.Picture> picture() async =>
      (await vg.loadPicture(SvgStringLoader(svg), null)).picture;
}

/// The shapes, decorations, graphics and icons that can be added to a design.
class Library {
  Library._(this.categories)
      : _byId = {
          for (final items in categories.values)
            for (final item in items) item.id: item,
        };

  static Library? _loaded;

  /// The icons are only read when somebody needs them.
  static Future<Library> load() async => _loaded ??= await _read();

  static Future<Library> _read() async {
    final data = await rootBundle.load('assets/library/icons.json');
    final json = jsonDecode(utf8.decode(Uint8List.sublistView(data)))
        as Map<String, dynamic>;
    return Library._({
      ..._drawn,
      for (final MapEntry(key: category, value: icons) in json.entries)
        category: [
          for (final MapEntry(:key, :value)
              in (icons as Map<String, dynamic>).entries)
            IconItem('$_prefix$key', _titleOf(key), value as String),
        ],
    });
  }

  /// Saved designs also name pictures by their path in the app's assets.
  static bool has(String asset) => asset.startsWith(_prefix);

  final Map<String, List<LibraryItem>> categories;
  final Map<String, LibraryItem> _byId;

  LibraryItem item(String id) =>
      _byId[id] ?? (throw ArgumentError.value(id, 'id', 'not in the library'));

  /// Everything that fits [search], or the whole [category] without one.
  List<LibraryItem> find(String search, String category) {
    final words = search.toLowerCase().split(' ')..removeWhere((w) => w == '');
    if (words.isEmpty) return categories[category]!;
    return [
      for (final MapEntry(:key, value: items) in categories.entries)
        for (final item in items)
          if (words.every(
            (word) => item.matches(word) || key.toLowerCase().contains(word),
          ))
            item,
    ];
  }

  static const _prefix = 'library:';

  /// What the item [id] is called.
  static String nameOf(String id) =>
      _titleOf(id.substring(_prefix.length).replaceFirst('shape-', ''));

  static String _titleOf(String key) =>
      key[0].toUpperCase() + key.substring(1).replaceAll('-', ' ');

  static ShapeItem _shape(String name, ShapeDrawer draw) => ShapeItem(
        '${_prefix}shape-${name.toLowerCase().replaceAll(' ', '-')}',
        name,
        draw,
      );

  static final _drawn = {
    'Shapes': [
      _shape('Circle', filled(circlePath)),
      _shape('Square', filled(squarePath)),
      _shape('Rounded square', filled(roundedPath)),
      _shape('Triangle', filled(trianglePath)),
      _shape('Rounded triangle', filled(roundedTrianglePath)),
      _shape('Diamond', filled(diamondPath)),
      _shape('Pentagon', filled(() => polygonPath(5))),
      _shape('Rounded pentagon', filled(roundedPentagonPath)),
      _shape('Hexagon', filled(() => polygonPath(6))),
      _shape('Rounded hexagon', filled(roundedHexagonPath)),
      _shape('Heptagon', filled(() => polygonPath(7))),
      _shape('Octagon', filled(() => polygonPath(8))),
      _shape('Star', filled(() => starPath(5, 0.42))),
      _shape('Rounded star', filled(roundedStarPath)),
      _shape('Slim star', filled(() => starPath(4, 0.22))),
      _shape('Six point star', filled(() => starPath(6, 0.58))),
      _shape('Eight point star', filled(() => starPath(8, 0.62))),
      _shape('Burst', filled(() => starPath(12, 0.5))),
      _shape('Seal', filled(() => starPath(40, 0.92))),
      _shape('Sunburst', filled(() => starPath(24, 0.25))),
      _shape('Scalloped circle', filled(() => scallopPath(12))),
      _shape('Wavy flower', filled(() => scallopPath(8, 0.12))),
      _shape('Heart', filled(heartPath)),
      _shape('Cross', filled(crossPath)),
      _shape('Rounded cross', filled(roundedCrossPath)),
      _shape('Arrow', filled(arrowPath)),
      _shape('Ring', filled(ringPath)),
      _shape('Half circle', filled(halfCirclePath)),
      _shape('Arch', filled(archPath)),
      _shape('Leaf', filled(leafPath)),
      _shape('Drop', filled(dropPath)),
      _shape('Crescent', filled(crescentPath)),
      _shape('Lightning', filled(lightningPath)),
      _shape('Cloud', filled(cloudPath)),
      _shape('Blob', filled(blobPath)),
      _shape('Flower', filled(flowerPath)),
      _shape('Speech bubble', filled(speechPath)),
      _shape('Shield', filled(shieldPath)),
      _shape('Ribbon', filled(ribbonPath)),
      _shape('Ticket', filled(ticketPath)),
    ],
    'Decorations': [
      _shape('Stripes', drawStripes),
      _shape('Dots', drawDots),
      _shape('Halftone', drawHalftone),
      _shape('Waves', drawWaves),
      _shape('Zigzag', drawZigzag),
      _shape('Rays', drawRays),
      _shape('Frame', drawFrame),
      _shape('Corners', drawBrackets),
      _shape('Laurel wreath', drawLaurel),
      _shape('Divider', drawDivider),
      _shape('Sparkles', drawSparkles),
      _shape('Confetti', drawConfetti),
    ],
    'Graphics': [
      _shape('Retro sunset', drawSunset),
      _shape('Mountains', drawMountains),
      _shape('Rainbow', drawRainbow),
      _shape('Ocean', drawOcean),
      _shape('Planet', drawPlanet),
      _shape('Cassette', drawCassette),
      _shape('Star badge', drawBadge),
    ],
  };
}
