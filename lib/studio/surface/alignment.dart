import 'dart:math' as math;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:vector_math/vector_math.dart' show Ray, Vector3;

enum AlignTo { left, center, right, top, middle, bottom }

/// A straight line on the product that an element was lined up with.
class Guide {
  const Guide({required this.part, required this.axis, required this.value});

  /// The guide is only drawn on this part.
  final String part;

  /// 0, 1 or 2 for x, y or z.
  final int axis;

  /// Where on [axis] the line is.
  final double value;

  @override
  bool operator ==(Object other) =>
      other is Guide &&
      other.part == part &&
      other.axis == axis &&
      other.value == value;

  @override
  int get hashCode => Object.hash(part, axis, value);
}

/// The side of the product that [anchor] faces, seen as a flat page. `across`
/// runs to the right of whoever looks at it, and up is up.
class Facing {
  Facing(Anchor anchor)
      : axis = anchor.normal.z.abs() > anchor.normal.x.abs() ? 0 : 2,
        _isNegative = anchor.normal.z.abs() > anchor.normal.x.abs()
            ? anchor.normal.z < 0
            : anchor.normal.x < 0;

  /// The axis of the model that runs across: 0 is x and 2 is z.
  final int axis;
  final bool _isNegative;

  /// The model's x grows to the right on the front, its z grows to the left on
  /// the wearer's left side.
  double get sign => (axis == 0) == _isNegative ? -1 : 1;

  Vector3 get across => axis == 0 ? Vector3(sign, 0, 0) : Vector3(0, 0, sign);

  /// The way to look at this side.
  Vector3 get _inwards {
    final to = _isNegative ? 1.0 : -1.0;
    return axis == 0 ? Vector3(0, 0, to) : Vector3(to, 0, 0);
  }

  bool matches(Facing other) =>
      other.axis == axis && other._isNegative == _isNegative;

  /// What is at [place] of this side.
  SurfaceHit? look(Garment garment, Vector3 place) {
    final back = _inwards * -2.0;
    final from = axis == 0
        ? Vector3(place.x, place.y, back.z)
        : Vector3(back.x, place.y, place.z);
    return garment.raycast(Ray.originDirection(from, _inwards));
  }
}

/// How far an element reaches to the sides and to the top, with its turn.
(double, double) _halfSize(DesignElement element, double height) {
  final (c, s) = (
    math.cos(element.anchor.turn).abs(),
    math.sin(element.anchor.turn).abs()
  );
  return (
    (element.width * c + height * s) / 2,
    (element.width * s + height * c) / 2,
  );
}

/// Lines up one element with the part of the product that it is on, and
/// several with each other.
List<DesignElement> align(
  Garment garment,
  List<DesignElement> elements,
  AlignTo to, {
  required double Function(DesignElement element) heightOf,
}) {
  final facing = Facing(elements.first.anchor);
  final isAcross = to.index < 3;
  final direction = isAcross ? facing.across : Vector3(0, 1, 0);
  final side = switch (to) {
    AlignTo.left || AlignTo.bottom => -1,
    AlignTo.center || AlignTo.middle => 0,
    AlignTo.right || AlignTo.top => 1,
  };

  double placeOf(DesignElement e) => e.anchor.position.dot(direction);
  double halfOf(DesignElement e) {
    final (half, tall) = _halfSize(e, heightOf(e));
    return isAcross ? half : tall;
  }

  final movable = [
    for (final element in elements)
      if (Facing(element.anchor).matches(facing)) element,
  ];
  double low;
  double high;
  if (movable.length == 1) {
    const hem = 0.01;
    final element = movable.single;
    low = placeOf(element) - _room(garment, element, facing, -direction) + hem;
    high = placeOf(element) + _room(garment, element, facing, direction) - hem;
  } else {
    low = [for (final e in movable) placeOf(e) - halfOf(e)].reduce(math.min);
    high = [for (final e in movable) placeOf(e) + halfOf(e)].reduce(math.max);
  }
  return [
    for (final element in movable)
      element.copyWith(
        anchor: _movedTo(
          garment,
          element.anchor,
          facing,
          direction,
          switch (side) {
            -1 => low + halfOf(element),
            1 => high - halfOf(element),
            _ => (low + high) / 2,
          },
        ),
      ),
  ];
}

/// How far the part under [element] goes on in [direction].
double _room(
  Garment garment,
  DesignElement element,
  Facing facing,
  Vector3 direction,
) {
  bool isOnPart(double distance) =>
      facing
          .look(garment, element.anchor.position + direction * distance)
          ?.part
          .name ==
      element.anchor.part;
  var room = 0.0;
  for (final step in [0.02, 0.002]) {
    while (room < 1 && isOnPart(room + step)) {
      room += step;
    }
  }
  return room;
}

Anchor _movedTo(
  Garment garment,
  Anchor anchor,
  Facing facing,
  Vector3 direction,
  double place,
) {
  final by = place - anchor.position.dot(direction);
  final hit = facing.look(garment, anchor.position + direction * by);
  return hit == null ? anchor : garment.anchorOn(hit, turn: anchor.turn);
}

/// Pulls things that are being moved to places that are probably meant.
class Snapping {
  const Snapping({
    required this.garment,
    required this.others,
    required this.isGridOn,
  });

  final Garment garment;

  /// The elements that stay where they are.
  final List<DesignElement> others;
  final bool isGridOn;

  static const _reach = 0.008;
  static const _turnReach = 4 * math.pi / 180;
  static const gridStep = 0.025;

  /// A close multiple of 45 degrees, or [turn] itself.
  static double snapTurn(double turn) {
    const step = math.pi / 4;
    final straight = (turn / step).round() * step;
    return (turn - straight).abs() < _turnReach ? straight : turn;
  }

  /// [anchor] or a better place close to it, and the lines that it is on then.
  (Anchor, List<Guide>) snap(Anchor anchor) {
    final facing = Facing(anchor);
    final offset = Vector3.zero();
    final lines = <(int, double)>[];
    for (final axis in [facing.axis, 1]) {
      final place = anchor.position[axis];
      double? best;
      void consider(double to) {
        final distance = (to - place).abs();
        if (distance < _reach &&
            (best == null || distance < (best! - place).abs() - 1e-4)) {
          best = to;
        }
      }

      if (axis == 0) consider(0); // The middle of the product.
      for (final other in others) {
        if (Facing(other.anchor).matches(facing)) {
          consider(other.anchor.position[axis]);
        }
      }
      if (best == null && isGridOn) {
        consider((place / gridStep).round() * gridStep);
      }
      if (best == null) continue;
      offset[axis] = best! - place;
      lines.add((axis, best!));
    }
    if (lines.isEmpty) return (anchor, const []);
    final hit = facing.look(garment, anchor.position + offset);
    if (hit == null || hit.part.name != anchor.part) return (anchor, const []);
    return (
      garment.anchorOn(hit, turn: anchor.turn),
      [
        for (final (axis, value) in lines)
          Guide(part: anchor.part, axis: axis, value: value),
      ],
    );
  }
}

/// Where the plane at [value] of [axis] cuts the triangles of a part. Each cut
/// is given as an edge and a share of that edge, twice.
void cutPart(
  GarmentPart part,
  int axis,
  double value,
  void Function(int triangle, List<(int, int, double)> ends) visit,
) {
  final (positions, indices) = (part.positions, part.indices);
  for (var i = 0; i < indices.length; i += 3) {
    final ends = <(int, int, double)>[];
    for (var k = 0; k < 3; k++) {
      final (a, b) = (indices[i + k], indices[i + (k + 1) % 3]);
      final from = positions[a * 3 + axis] - value;
      final to = positions[b * 3 + axis] - value;
      if ((from < 0) != (to < 0)) ends.add((a, b, from / (from - to)));
    }
    if (ends.length == 2) visit(i ~/ 3, ends);
  }
}
