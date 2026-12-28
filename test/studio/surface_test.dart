import 'dart:io';
import 'dart:math' as math;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' show Ray, Vector3;

void main() {
  final tshirt = Garment.fromGlb(
    File('assets/models/tshirt.glb').readAsBytesSync(),
  );
  final hoodie = Garment.fromGlb(
    File('assets/models/hoodie.glb').readAsBytesSync(),
    overlays: {'pocket': 'front'},
  );

  SurfaceHit look(Garment garment, Vector3 from, Vector3 to) =>
      garment.raycast(Ray.originDirection(from, (to - from)..normalize()))!;

  Anchor anchorOf(Garment garment, SurfaceHit hit) => Anchor(
        part: hit.part.name,
        position: hit.position,
        normal: garment.smoothNormal(hit, 0.05),
      );

  /// How much of the picture the patch covers. One is all of it, once.
  double coverageOf(ClothPatch patch) {
    // Counts on a grid, because the triangles reach past the picture.
    const steps = 60;
    var hits = 0;
    final s = patch.sources;
    for (var i = 0; i < steps * steps; i++) {
      final x = (i % steps + 0.5) / steps;
      final y = (i ~/ steps + 0.5) / steps;
      for (var t = 0; t < s.length; t += 6) {
        double side(int a, int b) =>
            (s[t + b] - s[t + a]) * (y - s[t + a + 1]) -
            (s[t + b + 1] - s[t + a + 1]) * (x - s[t + a]);
        final (p, q, r) = (side(0, 2), side(2, 4), side(4, 0));
        if ((p >= 0 && q >= 0 && r >= 0) || (p <= 0 && q <= 0 && r <= 0)) {
          hits++;
        }
      }
    }
    return hits / (steps * steps);
  }

  test('the models keep to the checklist', () {
    final models = [
      for (final file in Directory('assets/models').listSync())
        if (file.path.endsWith('.glb'))
          Garment.fromGlb((file as File).readAsBytesSync()),
    ];
    expect(models, hasLength(8));
    for (final garment in models) {
      final size = garment.max - garment.min;
      expect(size.y, inInclusiveRange(0.6, 1.05));
      expect((garment.max + garment.min).y.abs(), lessThan(0.05));
      final triangles =
          garment.parts.fold(0, (n, part) => n + part.indices.length ~/ 3);
      expect(triangles, lessThan(30000));
      expect(
        garment.printableParts.map((part) => part.name),
        containsAll(['front', 'back', 'sleeve_l', 'sleeve_r']),
      );
      for (final part in garment.printableParts) {
        expect(part.texCoords!.every((v) => v > 0 && v < 1), isTrue);
      }
    }
  });

  test('a line of sight finds the side that faces it', () {
    final z = Vector3(0, 0, 2);
    expect(look(tshirt, z, Vector3.zero()).part.name, 'front');
    expect(look(tshirt, -z, Vector3.zero()).part.name, 'back');
    // The wearer's left is on the right when looking at the front.
    expect(
      look(tshirt, Vector3(2, 0.4, 0), Vector3(0.3, 0.15, 0)).part.name,
      'sleeve_l',
    );
    final miss = Ray.originDirection(Vector3(1, 1, 2), Vector3(0, 0, -1));
    expect(tshirt.raycast(miss), isNull);
    // Into the hood, which has no print on the inside.
    final hood = Ray.originDirection(Vector3(0, 0.27, 2), Vector3(0, 0, -1));
    expect(hoodie.raycast(hood), isNull);
  });

  test('a print keeps its size and stands upright', () {
    for (final garment in [tshirt, hoodie]) {
      for (final from in [Vector3(0, 0.05, 2), Vector3(0, 0.05, -2)]) {
        final hit = look(garment, from, Vector3(0, 0.05, 0));
        final anchor = anchorOf(garment, hit);
        final map = ClothMap(garment, anchor, 0.2, 0.2);
        final [left, right, top, bottom, middle] = map.pointsAt(
          [(-0.05, 0), (0.05, 0), (0, 0.05), (0, -0.05), (0, 0)],
        );
        expect(middle!.distanceTo(hit.position), lessThan(0.004));
        expect(top!.y - bottom!.y, closeTo(0.1, 0.012));
        // To the right as seen from outside, not mirrored.
        final sign = from.z.sign;
        expect((right!.x - left!.x) * sign, closeTo(0.1, 0.015));
      }
    }
  });

  test('turning a print goes counter clockwise', () {
    final hit = look(tshirt, Vector3(0, 0, 2), Vector3.zero());
    final anchor = anchorOf(tshirt, hit).turned(math.pi / 2);
    final map = ClothMap(tshirt, anchor, 0.2, 0.2);
    final [middle, right] = map.pointsAt([(0, 0), (0.05, 0)]);
    expect(right!.y - middle!.y, closeTo(0.05, 0.006));
  });

  test('a print covers its place once, also across seams', () {
    final places = {
      'chest': (tshirt, Vector3(0, 0.1, 2), Vector3(0, 0.1, 0)),
      'side seam': (tshirt, Vector3(2, -0.15, 0), Vector3(0, -0.15, 0)),
      'sleeve': (tshirt, Vector3(1.5, 1, 0), Vector3(0.31, 0.17, 0)),
      'shoulder': (tshirt, Vector3(0.12, 2, 0), Vector3(0.12, 0, 0)),
      'pocket': (hoodie, Vector3(0, -0.29, 2), Vector3(0, -0.29, 0)),
      'hood': (hoodie, Vector3(2, 0.3, 0), Vector3(0, 0.3, 0)),
    };
    for (final MapEntry(key: name, value: (garment, from, to))
        in places.entries) {
      final anchor = anchorOf(garment, look(garment, from, to));
      final patch = ClothMap(garment, anchor, 0.12, 0.12).patch();
      // The pocket and the cloth behind it are both printed.
      final expected = name == 'pocket' ? 2 : 1;
      expect(coverageOf(patch), closeTo(expected, 0.09), reason: name);
    }
  });

  test('a print crosses a seam without a step', () {
    final hit = look(tshirt, Vector3(2, -0.15, 0), Vector3(0, -0.15, 0));
    final map = ClothMap(tshirt, anchorOf(tshirt, hit), 0.2, 0.2);
    final points = map.pointsAt(
      [for (var x = -0.08; x < 0.08; x += 0.004) (x, 0.0)],
    );
    for (var i = 1; i < points.length; i++) {
      final step = points[i]!.distanceTo(points[i - 1]!);
      expect(step, inInclusiveRange(0.002, 0.008));
    }
  });

  test('a touch finds its place on the print', () {
    final hit = look(tshirt, Vector3(0, 0.1, 2), Vector3(0, 0.1, 0));
    final map = ClothMap(tshirt, anchorOf(tshirt, hit), 0.2, 0.1);
    final beside = look(tshirt, Vector3(0.06, 0.13, 2), Vector3(0.06, 0.13, 0));
    final (x, y) = map.locate(beside)!;
    expect(x, closeTo(0.06, 0.01));
    expect(y, closeTo(0.03, 0.01));
    final back = look(tshirt, Vector3(0, 0.1, -2), Vector3(0, 0.1, 0));
    expect(map.locate(back), isNull);
  });

  test('prints find their place on another shape', () {
    final slim = Garment.fromGlb(
      File('assets/models/tshirt_slim.glb').readAsBytesSync(),
    );
    for (final (from, to, part) in [
      (Vector3(0, 0.1, 2), Vector3(0, 0.1, 0), 'front'),
      (Vector3(0.1, 0, -2), Vector3(0.1, 0, 0), 'back'),
    ]) {
      final before = anchorOf(tshirt, look(tshirt, from, to)).turned(0.4);
      final after = slim.adopt(before);
      expect(after.part, part);
      expect(after.turn, before.turn);
      expect(after.position.distanceTo(before.position), lessThan(0.05));
      // It is on the cloth.
      final hit =
          look(slim, after.position + after.normal * 0.02, after.position);
      expect(hit.position.distanceTo(after.position), lessThan(0.002));
    }
    // The hoodie's pocket is on no T-shirt.
    final pocket = Anchor(
      part: 'pocket',
      position: Vector3(0, -0.15, 0.16),
      normal: Vector3(0, 0, 1),
    );
    expect(tshirt.adopt(pocket).part, 'front');
  });
}
