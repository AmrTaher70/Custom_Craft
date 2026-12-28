import 'dart:math' as math;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/garment.dart';

/// Elements that move, turn and grow together, as if they were printed on one
/// sheet that lies on the cloth. A single element is a cluster too.
class Cluster {
  Cluster(this.garment, this.lead, List<DesignElement> elements)
      : _others = [
          for (final element in elements)
            if (element.id != lead.id) element,
        ] {
    if (_others.isEmpty) return;
    final map = _mapAround(lead.anchor, _reach);
    for (final element in _others) {
      final hit = garment.hitAt(element.anchor);
      _places.add(hit == null ? null : map.locate(hit));
    }
  }

  final Garment garment;

  /// The element that is being touched.
  final DesignElement lead;
  final List<DesignElement> _others;

  /// Where the others are on the sheet, from [lead]. Null for elements that are
  /// out of reach, such as on the other side of the product. They stay there.
  final List<(double, double)?> _places = [];

  double get _reach => _others.fold(
        0.0,
        (reach, other) => math.max(
          reach,
          // Along the cloth it is further than straight through the air.
          other.anchor.position.distanceTo(lead.anchor.position) * 1.6 + 0.03,
        ),
      );

  ClothMap _mapAround(Anchor anchor, double reach) =>
      ClothMap(garment, anchor, reach * 2, reach * 2);

  /// The elements after [lead] was put at [anchor] and everything became
  /// [scale] times as large. Null when one of them would leave the cloth.
  List<DesignElement>? placed(Anchor anchor, {double scale = 1}) {
    // Nothing may become too small or too large, or the parts would no longer
    // fit together.
    for (final element in [lead, ..._others]) {
      scale = scale.clamp(
        math.min(1, DesignElement.minWidth / element.width),
        math.max(1, DesignElement.maxWidth / element.width),
      );
    }
    final result = [
      lead.copyWith(anchor: anchor, width: lead.width * scale),
    ];
    if (_others.isEmpty) return result;
    final spots = _mapAround(anchor, _reach * math.max(1, scale)).pointsAt([
      for (final place in _places)
        place == null ? (0, 0) : (place.$1 * scale, place.$2 * scale),
    ]);
    final turned = anchor.turn - lead.anchor.turn;
    for (final (i, element) in _others.indexed) {
      final spot = spots[i];
      if (_places[i] != null && spot == null) return null;
      result.add(
        element.copyWith(
          width: element.width * scale,
          anchor: _places[i] == null
              ? element.anchor
              : garment.anchorOn(spot!, turn: element.anchor.turn + turned),
        ),
      );
    }
    return result;
  }
}
