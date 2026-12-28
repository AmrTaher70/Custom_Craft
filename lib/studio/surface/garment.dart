import 'dart:convert';
import 'dart:typed_data';

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:vector_math/vector_math.dart' show Ray, Vector3;

/// One named piece of a product: a sleeve, the collar, a cord.
class GarmentPart {
  const GarmentPart({
    required this.name,
    required this.material,
    required this.positions,
    required this.normals,
    required this.indices,
    this.texCoords,
    this.tangents,
  });

  final String name;
  final String material;
  final Float32List positions;
  final Float32List normals;
  final Uint16List indices;

  /// Only parts that can be printed on have a place in the print texture.
  final Float32List? texCoords;
  final Float32List? tangents;

  bool get isPrintable => texCoords != null;

  /// Cords and zips lie on the cloth, and prints pass below them.
  bool get isTrim => material == 'cord' || material == 'zip';
}

/// A point on the outside of a product.
class SurfaceHit {
  const SurfaceHit({
    required this.part,
    required this.triangle,
    required this.weights,
    required this.position,
    required this.normal,
  });

  final GarmentPart part;

  /// Among all printable triangles of the product.
  final int triangle;

  /// How much each corner of the triangle counts at this point.
  final (double, double, double) weights;
  final Vector3 position;
  final Vector3 normal;
}

/// A product's shape: its parts, how their pattern pieces are sewn together,
/// and where a line of sight meets it.
class Garment {
  Garment(
    this.parts, {
    required this.textureMetres,
    this.overlays = const {},
  }) {
    _index();
  }

  /// Reads a model made by tool/models/garments.py. Any GLB works that keeps to
  /// the checklist in TECHNICAL_GUIDELINES.md.
  factory Garment.fromGlb(
    Uint8List bytes, {
    Map<String, String> overlays = const {},
  }) {
    final data = ByteData.sublistView(bytes);
    if (data.getUint32(0, Endian.little) != 0x46546C67) {
      throw const FormatException('Not a GLB file');
    }
    final jsonLength = data.getUint32(12, Endian.little);
    final json = jsonDecode(utf8.decode(bytes.sublist(20, 20 + jsonLength)))
        as Map<String, dynamic>;
    final binary = 28 + jsonLength;

    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List).cast<Map<String, dynamic>>();
    final (accessors, views) = (list('accessors'), list('bufferViews'));
    final (meshes, materials) = (list('meshes'), list('materials'));

    // A copy, because the numbers may not start at a multiple of their size.
    ByteBuffer read(int accessor, int bytesPerItem) {
      final view = views[accessors[accessor]['bufferView'] as int];
      final start = binary +
          (view['byteOffset'] as int? ?? 0) +
          (accessors[accessor]['byteOffset'] as int? ?? 0);
      final length = (accessors[accessor]['count'] as int) * bytesPerItem;
      return bytes.sublist(start, start + length).buffer;
    }

    final asset = json['asset'] as Map<String, dynamic>;
    final extras = asset['extras'] as Map<String, dynamic>;
    return Garment(
      [
        for (final node in list('nodes'))
          () {
            final mesh = meshes[node['mesh'] as int];
            final primitive =
                (mesh['primitives'] as List).single as Map<String, dynamic>;
            final at = (primitive['attributes'] as Map).cast<String, int>();
            final uv = at['TEXCOORD_0'];
            final tangent = at['TANGENT'];
            return GarmentPart(
              name: node['name'] as String,
              material:
                  materials[primitive['material'] as int]['name'] as String,
              positions: read(at['POSITION']!, 12).asFloat32List(),
              normals: read(at['NORMAL']!, 12).asFloat32List(),
              indices: read(primitive['indices'] as int, 2).asUint16List(),
              texCoords: uv == null ? null : read(uv, 8).asFloat32List(),
              tangents:
                  tangent == null ? null : read(tangent, 16).asFloat32List(),
            );
          }(),
      ],
      textureMetres: (extras['atlasMetres'] as num).toDouble(),
      overlays: overlays,
    );
  }

  final List<GarmentPart> parts;

  /// How much cloth the whole print texture spans, from edge to edge.
  final double textureMetres;

  /// Parts that lie on top of another part, such as a pocket on the front. A
  /// print that touches one of the two continues on the other.
  final Map<String, String> overlays;

  late final Vector3 min;
  late final Vector3 max;

  late final List<GarmentPart> printableParts;

  /// The first triangle of each printable part, and one past the last.
  late final Int32List firstTriangle;

  // All printable triangles, three numbers or corners each.
  late final Int32List _partOf;
  late final Float32List _corners;
  late final Float32List _faceNormals;

  /// The edge sewn to each edge, or -1. Edge `t * 3 + k` runs from corner k of
  /// triangle t to the next corner. Edges inside a piece have none.
  late final Int32List seamPartner;

  /// The edges on the outline of each printable part.
  late final List<List<int>> outlines;

  static const _cornerFloats = 9;

  void _index() {
    final (low, high) = (Vector3.all(1e9), Vector3.all(-1e9));
    for (final part in parts) {
      for (var i = 0; i < part.positions.length; i += 3) {
        final p = _at(part.positions, i ~/ 3);
        Vector3.min(low, p, low);
        Vector3.max(high, p, high);
      }
    }
    min = low;
    max = high;

    printableParts = [
      for (final part in parts)
        if (part.isPrintable) part,
    ];
    final count =
        printableParts.fold(0, (n, part) => n + part.indices.length ~/ 3);
    _partOf = Int32List(count);
    _corners = Float32List(count * _cornerFloats);
    _faceNormals = Float32List(count * 3);
    seamPartner = Int32List(count * 3)..fillRange(0, count * 3, -1);
    firstTriangle = Int32List(printableParts.length + 1);

    // Pieces have their own corners along a seam. Corners in the same place are
    // the same point of the cloth, so give them one number.
    final places = <(int, int, int), int>{};
    int place(Vector3 p) => places.putIfAbsent(
          ((p.x * 1e5).round(), (p.y * 1e5).round(), (p.z * 1e5).round()),
          () => places.length,
        );
    final openEdges = <(int, int), int>{};
    var triangle = 0;
    final isInside = List.filled(count * 3, false);
    for (final (partIndex, part) in printableParts.indexed) {
      for (var i = 0; i < part.indices.length; i += 3, triangle++) {
        _partOf[triangle] = partIndex;
        final p = [
          for (var k = 0; k < 3; k++) _at(part.positions, part.indices[i + k])
        ];
        final normal = (p[1] - p[0]).cross(p[2] - p[0])..normalize();
        normal.copyIntoArray(_faceNormals, triangle * 3);
        final ids = [for (final corner in p) place(corner)];
        for (var k = 0; k < 3; k++) {
          p[k].copyIntoArray(_corners, triangle * _cornerFloats + k * 3);
          final (a, b) = (ids[k], ids[(k + 1) % 3]);
          final edge = triangle * 3 + k;
          final other = openEdges.remove((b, a));
          if (other == null) {
            openEdges[(a, b)] = edge;
          } else {
            if (partOf(other ~/ 3) == partIndex &&
                vertexOf(edge) == vertexOf(nextCorner(other))) {
              isInside[edge] = isInside[other] = true;
            } else {
              seamPartner[edge] = other;
              seamPartner[other] = edge;
            }
          }
        }
      }
      firstTriangle[partIndex + 1] = triangle;
    }
    outlines = [
      for (var part = 0; part < printableParts.length; part++)
        [
          for (var edge = firstTriangle[part] * 3;
              edge < firstTriangle[part + 1] * 3;
              edge++)
            if (!isInside[edge]) edge,
        ],
    ];
  }

  int partOf(int triangle) => _partOf[triangle];

  /// The number, within its part, of the point at a corner of a triangle.
  /// Corners are numbered like edges.
  int vertexOf(int corner) {
    final part = _partOf[corner ~/ 3];
    return printableParts[part].indices[corner - firstTriangle[part] * 3];
  }

  static int nextCorner(int corner) =>
      corner % 3 == 2 ? corner - 2 : corner + 1;

  int partIndexOf(String name) =>
      printableParts.indexWhere((part) => part.name == name);

  static Vector3 _at(Float32List list, int index) =>
      Vector3(list[index * 3], list[index * 3 + 1], list[index * 3 + 2]);

  Vector3 _corner(int triangle, int k) => _at(_corners, triangle * 3 + k);

  /// The first thing [ray] meets. Null when it misses, and also when it meets
  /// something that cannot be printed on, such as the inside of the hood.
  SurfaceHit? raycast(Ray ray) {
    final (o, d) = (ray.origin, ray.direction);
    var nearest = double.infinity;
    GarmentPart? hitPart;
    var hitTriangle = 0;
    var (hitU, hitV) = (0.0, 0.0);
    var first = 0; // Of the current part, among the printable triangles.
    for (final part in parts) {
      if (part.isTrim) continue;
      final (v, index) = (part.positions, part.indices);
      for (var i = 0; i < index.length; i += 3) {
        final (a, b, c) = (index[i] * 3, index[i + 1] * 3, index[i + 2] * 3);
        final (ax, ay, az) = (v[a], v[a + 1], v[a + 2]);
        final (ux, uy, uz) = (v[b] - ax, v[b + 1] - ay, v[b + 2] - az);
        final (wx, wy, wz) = (v[c] - ax, v[c + 1] - ay, v[c + 2] - az);
        final px = d.y * wz - d.z * wy;
        final py = d.z * wx - d.x * wz;
        final pz = d.x * wy - d.y * wx;
        final det = ux * px + uy * py + uz * pz;
        if (det < 1e-12) continue; // Seen from behind.
        final (tx, ty, tz) = (o.x - ax, o.y - ay, o.z - az);
        final s = (tx * px + ty * py + tz * pz) / det;
        if (s < 0 || s > 1) continue;
        final qx = ty * uz - tz * uy;
        final qy = tz * ux - tx * uz;
        final qz = tx * uy - ty * ux;
        final t = (d.x * qx + d.y * qy + d.z * qz) / det;
        if (t < 0 || s + t > 1) continue;
        final distance = (wx * qx + wy * qy + wz * qz) / det;
        if (distance <= 0 || distance >= nearest) continue;
        nearest = distance;
        hitPart = part;
        hitTriangle = first + i ~/ 3;
        (hitU, hitV) = (s, t);
      }
      if (part.isPrintable) first += index.length ~/ 3;
    }
    if (hitPart == null || !hitPart.isPrintable) return null;
    return hitOn(hitTriangle, (1 - hitU - hitV, hitU, hitV));
  }

  /// The point of [triangle] where its corners count as much as [weights].
  SurfaceHit hitOn(int triangle, (double, double, double) weights) {
    final index = _partOf[triangle];
    final part = printableParts[index];
    final corner = (triangle - firstTriangle[index]) * 3;
    Vector3 mix(Float32List values) =>
        _at(values, part.indices[corner]) * weights.$1 +
        _at(values, part.indices[corner + 1]) * weights.$2 +
        _at(values, part.indices[corner + 2]) * weights.$3;
    return SurfaceHit(
      part: part,
      triangle: triangle,
      weights: weights,
      position: mix(part.positions),
      normal: mix(part.normals)..normalize(),
    );
  }

  /// The direction the cloth faces around [hit], ignoring creases smaller than
  /// [radius]. Prints that followed every crease would jump while moving.
  Vector3 smoothNormal(SurfaceHit hit, double radius) {
    final sum = hit.normal * 1e-3;
    for (var triangle = 0; triangle < _partOf.length; triangle++) {
      final normal = _at(_faceNormals, triangle);
      if (normal.dot(hit.normal) < 0.2) continue;
      final distance = _corner(triangle, 0).distanceTo(hit.position);
      if (distance < radius) sum.add(normal * (1 - distance / radius));
    }
    return sum..normalize();
  }

  /// The point of the cloth under [anchor] moved by [offset].
  SurfaceHit? hitAt(Anchor anchor, [Vector3? offset]) {
    // Looks at the product from just above the anchor.
    final place = anchor.position + (offset ?? Vector3.zero());
    return raycast(
      Ray.originDirection(place + anchor.normal * 0.05, -anchor.normal),
    );
  }

  Anchor anchorOn(SurfaceHit hit, {double turn = 0, double radius = 0.05}) =>
      Anchor(
        part: hit.part.name,
        position: hit.position,
        normal: smoothNormal(hit, radius),
        turn: turn,
      );

  /// The place on the cloth closest to [anchor] moved by [offset].
  Anchor nearest(Anchor anchor, Vector3 offset) {
    final hit = hitAt(anchor, offset);
    final isFar =
        hit == null || hit.position.distanceTo(anchor.position + offset) > 0.1;
    return isFar ? anchor : anchorOn(hit, turn: anchor.turn);
  }

  /// The place for [anchor], which was on a product of another shape: the
  /// closest one that faces the same way, on the same part if there is one.
  Anchor adopt(Anchor anchor) {
    final part = partIndexOf(anchor.part);
    final (first, last) = part < 0
        ? (0, _partOf.length)
        : (firstTriangle[part], firstTriangle[part + 1]);
    var best = double.infinity;
    late int triangle;
    late Vector3 place;
    for (var t = first; t < last; t++) {
      final facing = _at(_faceNormals, t).dot(anchor.normal);
      final corners = [for (var k = 0; k < 3; k++) _corner(t, k)];
      final point = _closestIn(corners, anchor.position);
      // Facing away costs as much as being 10 cm further off.
      final cost = point.distanceTo(anchor.position) + (1 - facing) * 0.05;
      if (cost < best) (best, triangle, place) = (cost, t, point);
    }
    final hit = SurfaceHit(
      part: printableParts[_partOf[triangle]],
      triangle: triangle,
      weights: (1, 0, 0),
      position: place,
      normal: _at(_faceNormals, triangle),
    );
    return Anchor(
      part: hit.part.name,
      position: place,
      normal: smoothNormal(hit, 0.05),
      turn: anchor.turn,
    );
  }

  /// The point of a triangle that is closest to [p].
  static Vector3 _closestIn(List<Vector3> triangle, Vector3 p) {
    final [a, b, c] = triangle;
    final normal = (b - a).cross(c - a);
    final flat = p - normal * ((p - a).dot(normal) / normal.length2);
    var isInside = true;
    var closest = a;
    var best = double.infinity;
    for (final (from, to) in [(a, b), (b, c), (c, a)]) {
      final edge = to - from;
      if (edge.cross(flat - from).dot(normal) < 0) isInside = false;
      final along = ((p - from).dot(edge) / edge.length2).clamp(0.0, 1.0);
      final point = from + edge * along;
      final distance = point.distanceToSquared(p);
      if (distance < best) (best, closest) = (distance, point);
    }
    return isInside ? flat : closest;
  }
}
