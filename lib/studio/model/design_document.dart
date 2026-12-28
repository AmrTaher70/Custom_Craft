import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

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
        'turn': _short(turn),
      };

  static Vector3 _vector(Object? json) {
    final [x, y, z] = (json! as List).cast<num>();
    return Vector3(x.toDouble(), y.toDouble(), z.toDouble());
  }

  static List<double> _numbers(Vector3 v) =>
      [_short(v.x), _short(v.y), _short(v.z)];

  /// Five decimals are a hundredth of a millimetre.
  static double _short(double value) => double.parse(value.toStringAsFixed(5));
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
        'image' => ImageContent(json['file'] as String),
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
  const ImageContent(this.file);

  final String file;

  @override
  String get type => 'image';

  @override
  Map<String, dynamic> toJson() => {'file': file};
}

/// A shape or an icon that comes with the app, in one colour.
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
    );
  }

  static const minWidth = 0.02;
  static const maxWidth = 0.6;

  final String id;
  final String name;
  final ElementContent content;
  final Anchor anchor;

  /// In metres. The height follows from the picture.
  final double width;
  final double opacity;
  final bool visible;
  final bool locked;
  final PrintLook print;

  DesignElement copyWith({
    String? id,
    String? name,
    ElementContent? content,
    Anchor? anchor,
    double? width,
    double? opacity,
    PrintLook? print,
  }) =>
      DesignElement(
        id: id ?? this.id,
        name: name ?? this.name,
        content: content ?? this.content,
        anchor: anchor ?? this.anchor,
        width: (width ?? this.width).clamp(minWidth, maxWidth),
        opacity: opacity ?? this.opacity,
        visible: visible,
        locked: locked,
        print: print ?? this.print,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': content.type,
        'name': name,
        'anchor': anchor.toJson(),
        'width': Anchor._short(width),
        'opacity': Anchor._short(opacity),
        'visible': visible,
        'locked': locked,
        'print': print.name,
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

  /// The files of all photos in the design.
  Set<String> get imageFiles => {
        for (final element in elements)
          if (element.content case ImageContent(:final file)) file,
      };

  DesignDocument copyWith({
    DateTime? updatedAt,
    Color? color,
    String? fabric,
    String? style,
    int? modelVersion,
    String? size,
    List<DesignElement>? elements,
  }) =>
      DesignDocument(
        id: id,
        name: name,
        createdAt: createdAt,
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

String colorToHex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}'
        .toUpperCase();

Color colorFromHex(String hex) =>
    Color(0xff000000 | int.parse(hex.substring(1), radix: 16));
