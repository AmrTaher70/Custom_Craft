import 'package:custom_craft/studio/model/effects.dart';
import 'package:custom_craft/studio/model/json_values.dart';
import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

export 'package:custom_craft/studio/model/effects.dart';
export 'package:custom_craft/studio/model/json_values.dart';

/// Where an element sits: a point on the product and the direction it faces.
///
/// Lengths are metres in the model's own space. [turn] is in radians, counter
/// clockwise when looking at the element.
class Anchor {
  const Anchor({
    required this.part,
    required this.position,
    required this.normal,
    this.turn = 0,
  });

  factory Anchor.fromJson(Map<String, dynamic> json) => Anchor(
        part: json['part'] as String,
        position: _vector(json['position']),
        normal: _vector(json['normal'])..normalize(),
        turn: (json['turn'] as num).toDouble(),
      );

  final String part;
  final Vector3 position;
  final Vector3 normal;
  final double turn;

  Anchor turned(double by) =>
      Anchor(part: part, position: position, normal: normal, turn: turn + by);

  /// The directions of the element's right side and of its top.
  (Vector3 right, Vector3 up) get axes {
    // "Up" is up the product. On surfaces that face up or down it changes
    // smoothly to "away from the viewer", so shoulder prints read from the front.
    final lean = normal.y * normal.y * normal.y * normal.y * normal.y;
    final reference = Vector3(0, 1, -lean);
    final right = reference.cross(normal)..normalize();
    final up = normal.cross(right)..normalize();
    final (c, s) =
        (Offset.fromDirection(turn).dx, Offset.fromDirection(turn).dy);
    return (right * c + up * s, up * c - right * s);
  }

  Map<String, dynamic> toJson() => {
        'part': part,
        'position': _numbers(position),
        'normal': _numbers(normal),
        'turn': shortNumber(turn),
      };

  static Vector3 _vector(Object? json) {
    final [x, y, z] = (json! as List).cast<num>();
    return Vector3(x.toDouble(), y.toDouble(), z.toDouble());
  }

  static List<double> _numbers(Vector3 v) =>
      [shortNumber(v.x), shortNumber(v.y), shortNumber(v.z)];
}

/// What an element shows.
sealed class ElementContent {
  const ElementContent();

  String get type;
  Map<String, dynamic> toJson();

  static ElementContent fromJson(String type, Map<String, dynamic> json) =>
      switch (type) {
        'text' => TextContent(
            text: json['value'] as String,
            font: json['font'] as String,
            color: colorFromHex(json['color'] as String),
            align: TextAlign.values.byName(json['align'] as String),
          ),
        'image' => ImageContent(
            json['file'] as String,
            original: json['original'] as String?,
          ),
        'drawing' => DrawingContent.fromJson(json),
        'qr' => QrContent(
            data: json['value'] as String,
            color: colorFromHex(json['color'] as String),
            background: json['background'] == null
                ? null
                : colorFromHex(json['background'] as String),
          ),
        'shape' || 'icon' => PictureContent(
            type: type,
            asset: json['asset'] as String,
            color: colorFromHex(json['color'] as String),
          ),
        _ => throw FormatException('Unknown element type "$type"'),
      };
}

class TextContent extends ElementContent {
  const TextContent({
    required this.text,
    required this.font,
    required this.color,
    this.align = TextAlign.center,
  });

  final String text;
  final String font;
  final Color color;
  final TextAlign align;

  @override
  String get type => 'text';

  @override
  Map<String, dynamic> toJson() => {
        'value': text,
        'font': font,
        'color': colorToHex(color),
        'align': align.name,
      };
}

/// A photo or an AI picture, stored apart from the design under [file].
class ImageContent extends ElementContent {
  const ImageContent(this.file, {this.original});

  final String file;

  /// The photo from before its background was removed.
  final String? original;

  @override
  String get type => 'image';

  @override
  Map<String, dynamic> toJson() => {
        'file': file,
        if (original != null) 'original': original,
      };
}

/// A shape or an icon from the library, in one colour.
class PictureContent extends ElementContent {
  const PictureContent({
    required this.type,
    required this.asset,
    required this.color,
  });

  @override
  final String type;
  final String asset;
  final Color color;

  @override
  Map<String, dynamic> toJson() => {
        'asset': asset,
        'color': colorToHex(color),
      };
}

/// One line of a drawing. The points are shares of the drawing's width.
class Stroke {
  const Stroke({
    required this.points,
    required this.color,
    required this.width,
  });

  factory Stroke.fromJson(Map<String, dynamic> json) {
    final numbers = (json['points'] as List).map(numberFrom).toList();
    return Stroke(
      points: [
        for (var i = 0; i < numbers.length; i += 2)
          Offset(numbers[i], numbers[i + 1]),
      ],
      color: colorFromHex(json['color'] as String),
      width: numberFrom(json['width']),
    );
  }

  final List<Offset> points;
  final Color color;
  final double width;

  Map<String, dynamic> toJson() => {
        'color': colorToHex(color),
        'width': shortNumber(width),
        'points': [
          for (final point in points) ...[
            shortNumber(point.dx),
            shortNumber(point.dy),
          ],
        ],
      };
}

/// Something drawn by hand.
class DrawingContent extends ElementContent {
  const DrawingContent({required this.strokes, required this.aspect});

  factory DrawingContent.fromJson(Map<String, dynamic> json) => DrawingContent(
        strokes: [
          for (final stroke in json['strokes'] as List)
            Stroke.fromJson(stroke as Map<String, dynamic>),
        ],
        aspect: numberFrom(json['aspect']),
      );

  final List<Stroke> strokes;

  /// Height divided by width.
  final double aspect;

  @override
  String get type => 'drawing';

  @override
  Map<String, dynamic> toJson() => {
        'aspect': shortNumber(aspect),
        'strokes': [for (final stroke in strokes) stroke.toJson()],
      };
}

/// A QR code. Without a [background] the cloth shows between its squares.
class QrContent extends ElementContent {
  const QrContent({required this.data, required this.color, this.background});

  final String data;
  final Color color;
  final Color? background;

  @override
  String get type => 'qr';

  @override
  Map<String, dynamic> toJson() => {
        'value': data,
        'color': colorToHex(color),
        if (background != null) 'background': colorToHex(background!),
      };
}

enum PrintLook {
  /// Soaks into the cloth, so the weave shows through.
  fabric,

  /// Lies on top of the cloth as one even layer.
  flat,
}

/// One thing printed on the product.
class DesignElement {
  const DesignElement({
    required this.id,
    required this.name,
    required this.content,
    required this.anchor,
    required this.width,
    this.opacity = 1,
    this.visible = true,
    this.locked = false,
    this.print = PrintLook.fabric,
    this.effects = Effects.none,
    this.group,
  });

  factory DesignElement.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String;
    return DesignElement(
      id: json['id'] as String,
      name: json['name'] as String,
      content: ElementContent.fromJson(
        type,
        json[type] as Map<String, dynamic>,
      ),
      anchor: Anchor.fromJson(json['anchor'] as Map<String, dynamic>),
      width: (json['width'] as num).toDouble(),
      opacity: (json['opacity'] as num).toDouble(),
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      print: PrintLook.values.byName(json['print'] as String),
      effects: Effects.fromJson(
        json['effects'] as Map<String, dynamic>? ?? const {},
      ),
      group: json['group'] as String?,
    );
  }

  static const minWidth = 0.01;
  static const maxWidth = 0.6;

  final String id;
  final String name;
  final ElementContent content;
  final Anchor anchor;

  /// In metres, without its border and shadow. The height follows from the
  /// picture.
  final double width;
  final double opacity;
  final bool visible;
  final bool locked;
  final PrintLook print;
  final Effects effects;

  /// Elements with the same group are moved together.
  final String? group;

  DesignElement copyWith({
    String? id,
    String? name,
    ElementContent? content,
    Anchor? anchor,
    double? width,
    double? opacity,
    bool? visible,
    bool? locked,
    PrintLook? print,
    Effects? effects,
    String? Function()? group,
  }) =>
      DesignElement(
        id: id ?? this.id,
        name: name ?? this.name,
        content: content ?? this.content,
        anchor: anchor ?? this.anchor,
        width: (width ?? this.width).clamp(minWidth, maxWidth),
        opacity: opacity ?? this.opacity,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        print: print ?? this.print,
        effects: effects ?? this.effects,
        group: group == null ? this.group : group(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': content.type,
        'name': name,
        'anchor': anchor.toJson(),
        'width': shortNumber(width),
        'opacity': shortNumber(opacity),
        'visible': visible,
        'locked': locked,
        'print': print.name,
        if (effects.toJson() case final json when json.isNotEmpty)
          'effects': json,
        if (group != null) 'group': group,
        content.type: content.toJson(),
      };
}

/// Everything needed to show a design again and to keep editing it.
class DesignDocument {
  const DesignDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.productId,
    required this.modelVersion,
    required this.color,
    required this.fabric,
    this.style,
    this.size,
    this.elements = const [],
  });

  factory DesignDocument.fromJson(Map<String, dynamic> json) {
    final version = json['schema'];
    if (version != schema) {
      throw FormatException('Cannot read a design of schema $version');
    }
    final product = json['product'] as Map<String, dynamic>;
    return DesignDocument(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      productId: product['id'] as String,
      modelVersion: product['modelVersion'] as int,
      color: colorFromHex(product['color'] as String),
      fabric: product['fabric'] as String,
      style: product['style'] as String?,
      size: product['size'] as String?,
      elements: [
        for (final element in json['elements'] as List)
          DesignElement.fromJson(element as Map<String, dynamic>),
      ],
    );
  }

  /// Raise this, and convert older designs, when the meaning of a field changes.
  static const schema = 1;

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String productId;
  final int modelVersion;
  final Color color;
  final String fabric;

  /// Null in designs from before there were styles.
  final String? style;

  /// Null until one is chosen.
  final String? size;

  /// From bottom to top.
  final List<DesignElement> elements;

  /// The colours that were chosen for what is printed. Photos have their own.
  Set<Color> get printColors => {
        for (final element in elements)
          if (element.visible) ...[
            if (element.effects.border case final border? when border.width > 0)
              border.color,
            ...switch (element.content) {
              ImageContent() => const [],
              TextContent(:final color) => [color],
              PictureContent(:final color) => [color],
              QrContent(:final color, :final background) => [
                  color,
                  if (background != null) background,
                ],
              DrawingContent(:final strokes) => [
                  for (final stroke in strokes) stroke.color,
                ],
            },
          ],
      };

  /// The files of all photos in the design.
  Set<String> get imageFiles => {
        for (final element in elements)
          if (element.content
              case ImageContent(:final file, :final original)) ...[
            file,
            if (original != null) original
          ],
      };

  DesignDocument copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Color? color,
    String? fabric,
    String? style,
    int? modelVersion,
    String? size,
    List<DesignElement>? elements,
  }) =>
      DesignDocument(
        id: id ?? this.id,
        name: name,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        productId: productId,
        modelVersion: modelVersion ?? this.modelVersion,
        color: color ?? this.color,
        fabric: fabric ?? this.fabric,
        style: style ?? this.style,
        size: size ?? this.size,
        elements: elements ?? this.elements,
      );

  Map<String, dynamic> toJson() => {
        'schema': schema,
        'id': id,
        'name': name,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'product': {
          'id': productId,
          'modelVersion': modelVersion,
          'color': colorToHex(color),
          'fabric': fabric,
          if (style != null) 'style': style,
          if (size != null) 'size': size,
        },
        'elements': [for (final element in elements) element.toJson()],
      };
}
