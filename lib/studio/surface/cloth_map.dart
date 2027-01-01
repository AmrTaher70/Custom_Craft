import 'dart:math' as math;
import 'dart:typed_data';

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

/// A picture laid on the cloth, as if the pieces around it were spread out flat.
///
/// The picture has its own coordinates: metres from its middle, x to its right
/// and y to its top. On the piece in the middle these are the measures of the
/// flat pattern, so nothing is stretched, not even over a fold. Pieces sewn to
/// it are laid against the seam, so the picture runs on across it.
class ClothMap {
  ClothMap(this.garment, Anchor anchor, this.width, this.height) {
    final start = garment.partIndexOf(anchor.part);
    if (start < 0) return;
    _sheets.add(_firstSheet(start, anchor));
    _addOverlays();
    _addNeighbours();
    _addOverlays();
  }

  final Garment garment;

  /// Of the picture, in metres.
  final double width;
  final double height;

  final List<_Sheet> _sheets = [];

  /// More sheets than this only happens when a print covers everything.
  static const _maxSheets = 14;

  /// A piece that arrives twice within this distance is the same piece.
  static const _sameSheet = 0.05;

  _Sheet _firstSheet(int part, Anchor anchor) {
    final flat = _flatOf(part);
    final piece = garment.printableParts[part];
    final (right, up) = anchor.axes;

    // The closest point of the piece, and the points around it.
    var nearest = 0;
    var best = double.infinity;
    Vector3 at(int vertex) => Vector3(
          piece.positions[vertex * 3],
          piece.positions[vertex * 3 + 1],
          piece.positions[vertex * 3 + 2],
        );
    for (var i = 0; i < flat.length ~/ 2; i++) {
      final distance = at(i).distanceToSquared(anchor.position);
      if (distance < best) (nearest, best) = (i, distance);
    }
    final reach = math.max(0.06, math.max(width, height) / 2);
    final (from, to, weights) = (<double>[], <double>[], <double>[]);
    for (var i = 0; i < flat.length ~/ 2; i++) {
      final dx = flat[i * 2] - flat[nearest * 2];
      final dy = flat[i * 2 + 1] - flat[nearest * 2 + 1];
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance > reach) continue;
      final d = at(i) - anchor.position;
      from.addAll([flat[i * 2], flat[i * 2 + 1]]);
      to.addAll([d.dot(right), d.dot(up)]);
      weights.add(1 - distance / reach + 1e-3);
    }
    // This gives the direction. The place is exact only near the anchor.
    final turned = _Placement.fit(from, to, weights);
    final (from2, to2, weights2) = (<double>[], <double>[], <double>[]);
    for (var k = 0; k < weights.length; k++) {
      final d = to[k * 2] * to[k * 2] + to[k * 2 + 1] * to[k * 2 + 1];
      from2.addAll([from[k * 2], from[k * 2 + 1]]);
      to2.addAll([to[k * 2], to[k * 2 + 1]]);
      weights2.add(1 / (d * d + 1e-9));
    }
    final placement = turned.movedToFit(from2, to2, weights2);
    return _Sheet(part, placement.apply(flat));
  }

  final Map<int, Float32List> _flats = {};

  /// The pattern piece in metres, x to the right and y up.
  Float32List _flatOf(int part) => _flats[part] ??= () {
        final uv = garment.printableParts[part].texCoords!;
        final flat = Float32List(uv.length);
        for (var i = 0; i < uv.length; i += 2) {
          flat[i] = uv[i] * garment.textureMetres;
          flat[i + 1] = -uv[i + 1] * garment.textureMetres;
        }
        return flat;
      }();

  void _addNeighbours() {
    final done = <(_Sheet, int)>{};
    while (_sheets.length < _maxSheets) {
      final seams = [
        for (final sheet in _sheets) ..._seamsOf(sheet, done),
      ]..sort((a, b) => a.distance.compareTo(b.distance));
      if (seams.isEmpty) return;

      // The closest seam decides where the next piece lies. Other seams that
      // agree with it, such as the back of an armhole, are joined as well.
      final first = seams.first;
      var placement = first.placement();
      if (_isTaken(first, placement)) {
        done.addAll([for (final edge in first.edges) (first.from, edge)]);
        continue;
      }
      var joined = [first];
      for (final seam in seams.skip(1)) {
        if (seam.part == first.part && seam.missedBy(placement) < _sameSheet) {
          joined = [...joined, seam];
        }
      }
      placement = _Seam.together(joined);
      final sheet = _Sheet(
        first.part,
        _bend(placement.apply(_flatOf(first.part)), joined, placement),
      );
      for (final seam in seams) {
        final isJoined = joined.contains(seam);
        // The same piece again from another side, a little out of place.
        final isRepeat = !isJoined &&
            seam.part == sheet.part &&
            seam.missedBy(placement) < _sameSheet * 2;
        if (!isJoined && !isRepeat) continue;
        for (final edge in seam.edges) {
          done
            ..add((seam.from, edge))
            ..add((sheet, garment.seamPartner[edge]));
        }
      }
      _sheets.add(sheet);
    }
  }

  /// Whether other cloth already lies where [seam] would put the next piece.
  /// It happens after going round an opening, such as the neck.
  bool _isTaken(_Seam seam, _Placement placement) {
    final flat = _flatOf(seam.part);
    final step = (seam.edges.length / 5).ceil();
    var (taken, count) = (0, 0);
    for (var i = 0; i < seam.edges.length; i += step) {
      final corner = garment.seamPartner[seam.edges[i]] ~/ 3 * 3;
      final middle = Float32List(2);
      for (var k = 0; k < 3; k++) {
        final vertex = garment.vertexOf(corner + k) * 2;
        middle[0] += flat[vertex] / 3;
        middle[1] += flat[vertex + 1] / 3;
      }
      final [x, y] = placement.apply(middle);
      count++;
      if (_pointsAt([(x, y)], except: seam.from).single != null) taken++;
    }
    return taken * 2 > count;
  }

  bool _isNear(double x, double y, double margin) =>
      x.abs() < width / 2 + margin && y.abs() < height / 2 + margin;

  /// The seams of [sheet] that the picture crosses, one for each run of edges.
  List<_Seam> _seamsOf(_Sheet sheet, Set<(_Sheet, int)> done) {
    final xy = sheet.places;
    final crossed = <int>[];
    for (final edge in garment.outlines[sheet.part]) {
      if (garment.seamPartner[edge] < 0 || done.contains((sheet, edge))) {
        continue;
      }
      final a = garment.vertexOf(edge) * 2;
      final b = garment.vertexOf(Garment.nextCorner(edge)) * 2;
      if (_isNear((xy[a] + xy[b]) / 2, (xy[a + 1] + xy[b + 1]) / 2, 0.01)) {
        crossed.add(edge);
      }
    }
    // Edges that share a point belong to the same run.
    final runs = <List<int>>[];
    final runAt = <(int, int), List<int>>{};
    for (final edge in crossed) {
      final part = garment.partOf(garment.seamPartner[edge] ~/ 3);
      final ends = [
        (part, garment.vertexOf(edge)),
        (part, garment.vertexOf(Garment.nextCorner(edge))),
      ];
      final run = <int>[edge];
      for (final end in ends) {
        final other = runAt[end];
        if (other == null || identical(other, run)) continue;
        run.addAll(other.where((edge) => !run.contains(edge)));
        runs.remove(other);
      }
      runs.add(run);
      for (final member in run) {
        runAt[(part, garment.vertexOf(member))] = run;
        runAt[(part, garment.vertexOf(Garment.nextCorner(member)))] = run;
      }
    }
    return [for (final run in runs) _seam(sheet, run)];
  }

  _Seam _seam(_Sheet sheet, List<int> edges) {
    final part = garment.partOf(garment.seamPartner[edges.first] ~/ 3);
    final flat = _flatOf(part);
    final (from, to, weights) = (<double>[], <double>[], <double>[]);
    var distance = double.infinity;
    for (final edge in edges) {
      final partner = garment.seamPartner[edge];
      for (final (mine, theirs) in [
        (edge, Garment.nextCorner(partner)),
        (Garment.nextCorner(edge), partner),
      ]) {
        final here = garment.vertexOf(mine) * 2;
        final there = garment.vertexOf(theirs) * 2;
        final (x, y) = (sheet.places[here], sheet.places[here + 1]);
        from.addAll([flat[there], flat[there + 1]]);
        to.addAll([x, y]);
        final d = math.sqrt(x * x + y * y);
        distance = math.min(distance, d);
        weights.add(1 / (d + 0.02));
      }
    }
    return _Seam(sheet, part, edges, from, to, weights, distance);
  }

  /// Two curved edges that are sewn together do not match when they lie flat.
  /// Pulls [places] towards the seam, so that the picture stays in one piece.
  Float32List _bend(
    Float32List places,
    List<_Seam> seams,
    _Placement placement,
  ) {
    final (targets, gaps) = (<double>[], <double>[]);
    for (final seam in seams) {
      final reached = placement.apply(Float32List.fromList(seam.places));
      for (var i = 0; i < reached.length; i += 2) {
        targets.addAll([reached[i], reached[i + 1]]);
        gaps.addAll([
          seam.targets[i] - reached[i],
          seam.targets[i + 1] - reached[i + 1],
        ]);
      }
    }
    for (var i = 0; i < places.length; i += 2) {
      final (x, y) = (places[i], places[i + 1]);
      if (!_isNear(x, y, 0.06)) continue;
      var (sum, gx, gy) = (0.0, 0.0, 0.0);
      for (var k = 0; k < targets.length; k += 2) {
        final (dx, dy) = (x - targets[k], y - targets[k + 1]);
        final d = dx * dx + dy * dy + 1e-8;
        final weight = 1 / (d * d);
        sum += weight;
        gx += gaps[k] * weight;
        gy += gaps[k + 1] * weight;
      }
      places[i] += gx / sum;
      places[i + 1] += gy / sum;
    }
    return places;
  }

  /// A pocket has the same print as the cloth right behind it.
  void _addOverlays() {
    for (final MapEntry(key: top, value: base) in garment.overlays.entries) {
      final (topPart, basePart) =
          (garment.partIndexOf(top), garment.partIndexOf(base));
      for (final sheet in [..._sheets]) {
        if (sheet.part != topPart && sheet.part != basePart) continue;
        final other = sheet.part == topPart ? basePart : topPart;
        if (_sheets.any((sheet) => sheet.part == other)) continue;
        final (dx, dy) = _overlayShift(topPart, basePart);
        final sign = sheet.part == topPart ? -1 : 1;
        // Where [other]'s points are on this sheet's pattern piece, and from
        // there to the picture in the same way as this sheet.
        final placement = _Placement.fit(
          _flatOf(sheet.part),
          sheet.places,
          List.filled(sheet.places.length ~/ 2, 1),
        );
        final flat = Float32List.fromList(_flatOf(other));
        for (var i = 0; i < flat.length; i += 2) {
          flat[i] += dx * sign;
          flat[i + 1] += dy * sign;
        }
        _sheets.add(_Sheet(other, placement.apply(flat)));
      }
    }
  }

  static final Expando<Map<(int, int), (double, double)>> _shifts = Expando();

  /// How far a pocket's piece is from its place on the piece behind it. Both
  /// are cut straight, so there is no turn between them.
  (double, double) _overlayShift(int top, int base) =>
      (_shifts[garment] ??= {})[(top, base)] ??= () {
        final (topPart, basePart) =
            (garment.printableParts[top], garment.printableParts[base]);
        final (topFlat, baseFlat) = (_flatOf(top), _flatOf(base));
        var (x, y) = (0.0, 0.0);
        final count = topFlat.length ~/ 2;
        for (var i = 0; i < count; i++) {
          var best = double.infinity;
          var nearest = 0;
          for (var j = 0; j < baseFlat.length ~/ 2; j++) {
            var d = 0.0;
            for (var k = 0; k < 3; k++) {
              final gap =
                  topPart.positions[i * 3 + k] - basePart.positions[j * 3 + k];
              d += gap * gap;
            }
            if (d < best) (best, nearest) = (d, j);
          }
          x += baseFlat[nearest * 2] - topFlat[i * 2];
          y += baseFlat[nearest * 2 + 1] - topFlat[i * 2 + 1];
        }
        return (x / count, y / count);
      }();

  /// Where [hit] is on the picture. Null when it is on cloth further away.
  (double, double)? locate(SurfaceHit hit) {
    final part = garment.printableParts.indexOf(hit.part);
    final (wa, wb, wc) = hit.weights;
    (double, double)? best;
    for (final sheet in _sheets) {
      if (sheet.part != part) continue;
      final corner = hit.triangle * 3;
      final a = garment.vertexOf(corner) * 2;
      final b = garment.vertexOf(corner + 1) * 2;
      final c = garment.vertexOf(corner + 2) * 2;
      final xy = sheet.places;
      final x = xy[a] * wa + xy[b] * wb + xy[c] * wc;
      final y = xy[a + 1] * wa + xy[b + 1] * wb + xy[c + 1] * wc;
      if (best == null || x.abs() + y.abs() < best.$1.abs() + best.$2.abs()) {
        best = (x, y);
      }
    }
    return best;
  }

  /// Where the picture lies on the flat pattern piece of [part]: its middle in
  /// metres, x to the right and y up, and its turn counter clockwise. Null when
  /// it is not on that piece.
  ({double x, double y, double turn})? placeOn(int part) {
    final sheet = _sheets.where((sheet) => sheet.part == part).firstOrNull;
    if (sheet == null) return null;
    final _Placement(:dx, :dy, :cos, :sin) = _Placement.fit(
      sheet.places,
      _flatOf(part),
      List.filled(sheet.places.length ~/ 2, 1),
    );
    return (x: dx, y: dy, turn: math.atan2(sin, cos));
  }

  /// The outline of the flat piece of [part], as pairs of points, in the same
  /// measures as [placeOn].
  Float32List outlineOf(int part) {
    final flat = _flatOf(part);
    return Float32List.fromList([
      for (final edge in garment.outlines[part])
        for (final corner in [edge, Garment.nextCorner(edge)])
          for (final k in [0, 1]) flat[garment.vertexOf(corner) * 2 + k],
    ]);
  }

  /// All pieces that the picture reaches.
  Set<int> get touchedParts {
    final touched = <int>{};
    for (final sheet in _sheets) {
      _forEachTriangle(sheet, (_, __, ___, ____) => touched.add(sheet.part));
    }
    return touched;
  }

  /// The triangles under the picture. See [ClothPatch].
  ///
  /// [bleed] is how far, in texture units, the picture continues past the edge
  /// of a pattern piece. Without it a thin line shows along seams.
  ClothPatch patch({double bleed = 0}) {
    final (targets, sources) = (<double>[], <double>[]);
    // Around a sleeve or a neck, a piece can be reached from two sides. The way
    // that was found first is the shorter one.
    final painted = <int>{};
    for (final sheet in _sheets) {
      final uv = garment.printableParts[sheet.part].texCoords!;
      final open = {for (final edge in garment.outlines[sheet.part]) edge};
      _forEachTriangle(sheet, (triangle, a, b, c) {
        if (!painted.add(triangle)) return;
        final corners = [
          for (final vertex in [a, b, c]) (uv[vertex * 2], uv[vertex * 2 + 1]),
        ];
        final places = [
          for (final vertex in [a, b, c])
            (
              sheet.places[vertex * 2] / width + 0.5,
              0.5 - sheet.places[vertex * 2 + 1] / height,
            ),
        ];
        for (var k = 0; k < 3; k++) {
          targets.addAll([corners[k].$1, corners[k].$2]);
          sources.addAll([places[k].$1, places[k].$2]);
        }
        if (bleed == 0) return;
        for (var k = 0; k < 3; k++) {
          if (open.contains(triangle * 3 + k)) {
            _extend(corners, places, k, bleed, targets, sources);
          }
        }
      });
    }
    return ClothPatch(
      Float32List.fromList(targets),
      Float32List.fromList(sources),
    );
  }

  void _forEachTriangle(
    _Sheet sheet,
    void Function(int triangle, int a, int b, int c) visit,
  ) {
    final (w, h) = (width / 2, height / 2);
    final xy = sheet.places;
    final end = garment.firstTriangle[sheet.part + 1];
    for (var t = garment.firstTriangle[sheet.part]; t < end; t++) {
      final a = garment.vertexOf(t * 3);
      final b = garment.vertexOf(t * 3 + 1);
      final c = garment.vertexOf(t * 3 + 2);
      final (ax, bx, cx) = (xy[a * 2], xy[b * 2], xy[c * 2]);
      final (ay, by, cy) = (xy[a * 2 + 1], xy[b * 2 + 1], xy[c * 2 + 1]);
      if (math.min(ax, math.min(bx, cx)) < w &&
          math.max(ax, math.max(bx, cx)) > -w &&
          math.min(ay, math.min(by, cy)) < h &&
          math.max(ay, math.max(by, cy)) > -h) {
        visit(t, a, b, c);
      }
    }
  }

  /// The points of the product at the given [places] on the picture. Null
  /// where there is no cloth, such as in the neck opening.
  List<SurfaceHit?> pointsAt(List<(double, double)> places) =>
      _pointsAt(places);

  List<SurfaceHit?> _pointsAt(
    List<(double, double)> places, {
    _Sheet? except,
  }) {
    final points = List<SurfaceHit?>.filled(places.length, null);
    for (final sheet in _sheets) {
      if (sheet == except) continue;
      final xy = sheet.places;
      _forEachTriangle(sheet, (triangle, a, b, c) {
        final (ax, ay) = (xy[a * 2], xy[a * 2 + 1]);
        final (ux, uy) = (xy[b * 2] - ax, xy[b * 2 + 1] - ay);
        final (vx, vy) = (xy[c * 2] - ax, xy[c * 2 + 1] - ay);
        final det = ux * vy - uy * vx;
        if (det.abs() < 1e-14) return;
        for (var i = 0; i < places.length; i++) {
          if (points[i] != null) continue;
          final (x, y) = (places[i].$1 - ax, places[i].$2 - ay);
          final s = (x * vy - y * vx) / det;
          final t = (ux * y - uy * x) / det;
          if (s < -1e-3 || t < -1e-3 || s + t > 1.001) continue;
          points[i] = garment.hitOn(triangle, (1 - s - t, s, t));
        }
      });
    }
    return points;
  }

  /// Adds a strip outside edge [k], continuing the picture of the triangle.
  static void _extend(
    List<(double, double)> uv,
    List<(double, double)> st,
    int k,
    double bleed,
    List<double> targets,
    List<double> sources,
  ) {
    final ((ax, ay), (bx, by)) = (uv[k], uv[(k + 1) % 3]);
    final (cx, cy) = uv[(k + 2) % 3];
    final (ex, ey) = (bx - ax, by - ay);
    final length = math.sqrt(ex * ex + ey * ey);
    if (length < 1e-9) return;
    var (ox, oy) = (ey / length, -ex / length);
    final height = (cx - ax) * ox + (cy - ay) * oy;
    if (height.abs() < 1e-9) return;
    if (height > 0) (ox, oy) = (-ox, -oy);
    // How the picture changes per texture unit when leaving across the edge.
    final along = ((cx - ax) * ex + (cy - ay) * ey) / (length * length);
    final ((sa, ta), (sb, tb)) = (st[k], st[(k + 1) % 3]);
    final (sc, tc) = st[(k + 2) % 3];
    final step = bleed / height.abs();
    final ds = (sa + (sb - sa) * along - sc) * step;
    final dt = (ta + (tb - ta) * along - tc) * step;
    final (aox, aoy) = (ax + ox * bleed, ay + oy * bleed);
    final (box, boy) = (bx + ox * bleed, by + oy * bleed);
    targets.addAll([ax, ay, bx, by, box, boy, ax, ay, box, boy, aox, aoy]);
    sources.addAll([
      ...[sa, ta, sb, tb, sb + ds, tb + dt],
      ...[sa, ta, sb + ds, tb + dt, sa + ds, ta + dt],
    ]);
  }
}

/// Triangles to paint. Each corner has a place in the print texture ([targets],
/// 0 to 1) and in the picture ([sources], 0 to 1 inside the picture).
class ClothPatch {
  const ClothPatch(this.targets, this.sources);

  final Float32List targets;
  final Float32List sources;

  bool get isEmpty => targets.isEmpty;
}

/// One pattern piece spread out around the picture.
class _Sheet {
  const _Sheet(this.part, this.places);

  final int part;

  /// Where each point of the piece is on the picture.
  final Float32List places;
}

/// A run of edges where [from] is sewn to a piece that has no place yet.
class _Seam {
  const _Seam(
    this.from,
    this.part,
    this.edges,
    this.places,
    this.targets,
    this.weights,
    this.distance,
  );

  final _Sheet from;
  final int part;
  final List<int> edges;

  /// Points on the new piece, and where they have to be on the picture.
  final List<double> places;
  final List<double> targets;
  final List<double> weights;

  /// From the middle of the picture.
  final double distance;

  _Placement placement() => _Placement.fit(places, targets, weights);

  static _Placement together(List<_Seam> seams) => _Placement.fit(
        [for (final seam in seams) ...seam.places],
        [for (final seam in seams) ...seam.targets],
        [for (final seam in seams) ...seam.weights],
      );

  /// The average distance between this seam and where [placement] puts it.
  double missedBy(_Placement placement) {
    final reached = placement.apply(Float32List.fromList(places));
    var sum = 0.0;
    for (var i = 0; i < reached.length; i += 2) {
      final (dx, dy) =
          (reached[i] - targets[i], reached[i + 1] - targets[i + 1]);
      sum += math.sqrt(dx * dx + dy * dy);
    }
    return sum / (reached.length / 2);
  }
}

/// A turn followed by a move, without any stretching.
class _Placement {
  const _Placement(this.cos, this.sin, this.dx, this.dy);

  /// The placement that brings [from] closest to [to]. Points are pairs of
  /// numbers.
  factory _Placement.fit(
    List<double> from,
    List<double> to,
    List<double> weights,
  ) {
    final (fx, fy) = _middle(from, weights);
    final (tx, ty) = _middle(to, weights);
    var (c, s) = (0.0, 0.0);
    for (var k = 0; k < weights.length; k++) {
      final (ax, ay) = (from[k * 2] - fx, from[k * 2 + 1] - fy);
      final (bx, by) = (to[k * 2] - tx, to[k * 2 + 1] - ty);
      c += weights[k] * (ax * bx + ay * by);
      s += weights[k] * (ax * by - ay * bx);
    }
    final length = math.sqrt(c * c + s * s);
    if (length == 0) return _Placement(1, 0, tx - fx, ty - fy);
    (c, s) = (c / length, s / length);
    return _Placement(c, s, tx - (c * fx - s * fy), ty - (s * fx + c * fy));
  }

  final double cos;
  final double sin;
  final double dx;
  final double dy;

  /// The same turn with a new move.
  _Placement movedToFit(
    List<double> from,
    List<double> to,
    List<double> weights,
  ) {
    final (fx, fy) = _middle(from, weights);
    final (tx, ty) = _middle(to, weights);
    return _Placement(
      cos,
      sin,
      tx - (cos * fx - sin * fy),
      ty - (sin * fx + cos * fy),
    );
  }

  static (double, double) _middle(List<double> points, List<double> weights) {
    var (x, y, sum) = (0.0, 0.0, 0.0);
    for (var k = 0; k < weights.length; k++) {
      x += points[k * 2] * weights[k];
      y += points[k * 2 + 1] * weights[k];
      sum += weights[k];
    }
    return (x / sum, y / sum);
  }

  Float32List apply(Float32List points) {
    final result = Float32List(points.length);
    for (var i = 0; i < points.length; i += 2) {
      final (x, y) = (points[i], points[i + 1]);
      result[i] = cos * x - sin * y + dx;
      result[i + 1] = sin * x + cos * y + dy;
    }
    return result;
  }
}
