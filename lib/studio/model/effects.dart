import 'package:custom_craft/studio/model/json_values.dart';
import 'package:flutter/painting.dart';

/// The outline that a photo is cut to.
enum MaskShape {
  none('None', isSquare: false),
  rounded('Rounded', isSquare: false),
  arch('Arch', isSquare: false),
  circle('Circle'),
  blob('Blob'),
  heart('Heart'),
  star('Star'),
  hexagon('Hexagon');

  const MaskShape(this.label, {this.isSquare = true});

  final String label;

  /// Takes the middle of the photo as a square. The others fit any photo.
  final bool isSquare;
}

enum PhotoFilter {
  none('Original'),
  mono('Mono'),
  sepia('Sepia'),
  vivid('Vivid'),
  faded('Faded'),
  warm('Warm'),
  cool('Cool'),
  invert('Invert');

  const PhotoFilter(this.label);

  final String label;
}

/// A line around the outline of an element. Its [width] is a share of the
/// element's shorter side.
class Outline {
  const Outline({required this.color, this.width = 0.04});

  factory Outline.fromJson(Map<String, dynamic> json) => Outline(
        color: colorFromHex(json['color'] as String),
        width: numberFrom(json['width']),
      );

  static const maxWidth = 0.12;

  final Color color;
  final double width;

  Map<String, dynamic> toJson() =>
      {'color': colorToHex(color), 'width': shortNumber(width)};
}

/// A printed shadow. Lengths are shares of the element's shorter side.
class DropShadow {
  const DropShadow({
    required this.color,
    this.distance = 0.05,
    this.blur = 0.04,
  });

  factory DropShadow.fromJson(Map<String, dynamic> json) => DropShadow(
        color: colorFromHex(json['color'] as String),
        distance: numberFrom(json['distance']),
        blur: numberFrom(json['blur']),
      );

  static const maxDistance = 0.2;
  static const maxBlur = 0.12;

  final Color color;

  /// To the bottom right.
  final double distance;
  final double blur;

  DropShadow copyWith({Color? color, double? distance, double? blur}) =>
      DropShadow(
        color: color ?? this.color,
        distance: distance ?? this.distance,
        blur: blur ?? this.blur,
      );

  Map<String, dynamic> toJson() => {
        'color': colorToHex(color),
        'distance': shortNumber(distance),
        'blur': shortNumber(blur),
      };
}

/// Two colours that flow into each other across the element.
class TwoColors {
  const TwoColors(this.from, this.to, {this.angle = 90});

  factory TwoColors.fromJson(Map<String, dynamic> json) => TwoColors(
        colorFromHex(json['from'] as String),
        colorFromHex(json['to'] as String),
        angle: numberFrom(json['angle']),
      );

  final Color from;
  final Color to;

  /// In degrees. 0 runs to the right and 90 to the bottom.
  final double angle;

  Map<String, dynamic> toJson() => {
        'from': colorToHex(from),
        'to': colorToHex(to),
        'angle': shortNumber(angle),
      };
}

/// The element again and again. The width of the element is then the width of
/// the whole pattern.
class Repeat {
  const Repeat({
    this.columns = 3,
    this.rows = 3,
    this.gap = 0.2,
    this.isShifted = false,
  });

  factory Repeat.fromJson(Map<String, dynamic> json) => Repeat(
        columns: json['columns'] as int,
        rows: json['rows'] as int,
        gap: numberFrom(json['gap']),
        isShifted: json['shifted'] as bool,
      );

  static const maxCount = 12;

  final int columns;
  final int rows;

  /// Between two copies, as a share of one copy's width.
  final double gap;

  /// Moves every second row by half a step, as in a brick wall.
  final bool isShifted;

  Repeat copyWith({int? columns, int? rows, double? gap, bool? isShifted}) =>
      Repeat(
        columns: columns ?? this.columns,
        rows: rows ?? this.rows,
        gap: gap ?? this.gap,
        isShifted: isShifted ?? this.isShifted,
      );

  Map<String, dynamic> toJson() => {
        'columns': columns,
        'rows': rows,
        'gap': shortNumber(gap),
        'shifted': isShifted,
      };
}

/// What is done to an element's picture before it is printed, in this order:
/// crop, colours, flip, mask, border, shadow, repeat. The picture itself is
/// never changed, so everything can be undone.
class Effects {
  const Effects({
    this.crop = fullPicture,
    this.filter = PhotoFilter.none,
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.gradient,
    this.flipX = false,
    this.flipY = false,
    this.mask = MaskShape.none,
    this.border,
    this.shadow,
    this.repeat,
  });

  factory Effects.fromJson(Map<String, dynamic> json) {
    T? part<T>(String key, T Function(Map<String, dynamic>) read) =>
        json[key] == null ? null : read(json[key] as Map<String, dynamic>);
    final crop = (json['crop'] as List?)?.map(numberFrom).toList();
    return Effects(
      crop: crop == null
          ? fullPicture
          : Rect.fromLTRB(crop[0], crop[1], crop[2], crop[3]),
      filter: PhotoFilter.values.byName(json['filter'] as String? ?? 'none'),
      brightness: numberFrom(json['brightness'] ?? 0),
      contrast: numberFrom(json['contrast'] ?? 0),
      saturation: numberFrom(json['saturation'] ?? 0),
      gradient: part('gradient', TwoColors.fromJson),
      flipX: json['flipX'] as bool? ?? false,
      flipY: json['flipY'] as bool? ?? false,
      mask: MaskShape.values.byName(json['mask'] as String? ?? 'none'),
      border: part('border', Outline.fromJson),
      shadow: part('shadow', DropShadow.fromJson),
      repeat: part('repeat', Repeat.fromJson),
    );
  }

  static const none = Effects();
  static const fullPicture = Rect.fromLTRB(0, 0, 1, 1);

  /// The part of the picture that is kept. 0 to 1 is the whole picture.
  final Rect crop;
  final PhotoFilter filter;

  /// From -1 to 1. Zero changes nothing.
  final double brightness;
  final double contrast;
  final double saturation;

  /// Replaces the colour of a text, a shape or an icon.
  final TwoColors? gradient;
  final bool flipX;
  final bool flipY;
  final MaskShape mask;
  final Outline? border;
  final DropShadow? shadow;
  final Repeat? repeat;

  /// [gradient], [border], [shadow] and [repeat] are functions, because null
  /// takes them away.
  Effects copyWith({
    Rect? crop,
    PhotoFilter? filter,
    double? brightness,
    double? contrast,
    double? saturation,
    TwoColors? Function()? gradient,
    bool? flipX,
    bool? flipY,
    MaskShape? mask,
    Outline? Function()? border,
    DropShadow? Function()? shadow,
    Repeat? Function()? repeat,
  }) =>
      Effects(
        crop: crop ?? this.crop,
        filter: filter ?? this.filter,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        saturation: saturation ?? this.saturation,
        gradient: gradient == null ? this.gradient : gradient(),
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
        mask: mask ?? this.mask,
        border: border == null ? this.border : border(),
        shadow: shadow == null ? this.shadow : shadow(),
        repeat: repeat == null ? this.repeat : repeat(),
      );

  /// Only what differs from the plain picture.
  Map<String, dynamic> toJson() => {
        if (crop != fullPicture)
          'crop': [
            for (final side in [crop.left, crop.top, crop.right, crop.bottom])
              shortNumber(side),
          ],
        if (filter != PhotoFilter.none) 'filter': filter.name,
        if (brightness != 0) 'brightness': shortNumber(brightness),
        if (contrast != 0) 'contrast': shortNumber(contrast),
        if (saturation != 0) 'saturation': shortNumber(saturation),
        if (gradient != null) 'gradient': gradient!.toJson(),
        if (flipX) 'flipX': true,
        if (flipY) 'flipY': true,
        if (mask != MaskShape.none) 'mask': mask.name,
        if (border != null) 'border': border!.toJson(),
        if (shadow != null) 'shadow': shadow!.toJson(),
        if (repeat != null) 'repeat': repeat!.toJson(),
      };
}
