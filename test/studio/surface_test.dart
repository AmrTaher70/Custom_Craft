import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/alignment.dart';
import 'package:custom_craft/studio/surface/cloth_map.dart';
import 'package:custom_craft/studio/surface/cluster.dart';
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

  List<Vector3?> pointsOf(ClothMap map, List<(double, double)> places) =>
      [for (final hit in map.pointsAt(places)) hit?.position];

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
        final [left, right, top, bottom, middle] = pointsOf(
          map,
          [(-0.05, 0), (0.05, 0), (0, 0.05), (0, -0.05), (0, 0)],
        );
        expect(middle!.distanceTo(hit.position), lessThan(0.004));
        expect(top!.y - bottom!.y, closeTo(0.1, 0.02));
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
    final [middle, right] = pointsOf(map, [(0, 0), (0.05, 0)]);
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
    final points = pointsOf(
      map,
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

  DesignElement element(String id, Anchor anchor, {double width = 0.06}) =>
      DesignElement(
        id: id,
        name: id,
        content: const QrContent(data: 'x', color: Color(0xff000000)),
        anchor: anchor,
        width: width,
      );

  Anchor frontAt(double x, double y) =>
      anchorOf(tshirt, look(tshirt, Vector3(x, y, 2), Vector3(x, y, 0)));

  test('a group keeps its shape while it moves, turns and grows', () {
    final a = element('a', frontAt(-0.05, 0));
    final b = element('b', frontAt(0.05, 0));
    final cluster = Cluster(tshirt, a, [a, b]);
    double gap(List<DesignElement> all) =>
        all[0].anchor.position.distanceTo(all[1].anchor.position);

    final moved = cluster.placed(frontAt(-0.05, 0.1))!;
    // Along the cloth it is the same. Through the air it changes with folds.
    expect(gap(moved), closeTo(gap([a, b]), 0.016));
    final back = Cluster(tshirt, moved.first, moved).placed(a.anchor)!;
    expect(
      back.last.anchor.position.distanceTo(b.anchor.position),
      lessThan(0.004),
    );
    expect(moved.last.anchor.position.y, closeTo(0.1, 0.01));

    final turned = cluster.placed(a.anchor.turned(math.pi / 2))!;
    expect(turned.last.anchor.position.y, closeTo(0.1, 0.02));
    expect(turned.last.anchor.turn, closeTo(math.pi / 2, 1e-6));

    final grown = cluster.placed(a.anchor, scale: 1.5)!;
    expect(gap(grown), closeTo(gap([a, b]) * 1.5, 0.015));
    expect(grown.last.width, closeTo(0.09, 1e-6));

    // One of them would hang below the hem.
    final low = frontAt(-0.05, tshirt.min.y + 0.04).turned(-math.pi / 2);
    expect(cluster.placed(low), isNull);
  });

  test('one element lines up with its part, several with each other', () {
    double height(DesignElement element) => element.width;
    final alone = element('a', frontAt(0.03, 0.02));
    double xOf(DesignElement element) => element.anchor.position.x;

    final [centred] = align(tshirt, [alone], AlignTo.center, heightOf: height);
    expect(xOf(centred), closeTo(0, 0.004));
    final [left] = align(tshirt, [alone], AlignTo.left, heightOf: height);
    final [right] = align(tshirt, [alone], AlignTo.right, heightOf: height);
    expect(xOf(left), lessThan(-0.12));
    expect(xOf(right), closeTo(-xOf(left), 0.01));
    expect(left.anchor.part, 'front');

    final wide = element('b', frontAt(-0.1, 0.1), width: 0.1);
    final lined = align(tshirt, [alone, wide], AlignTo.left, heightOf: height);
    expect(xOf(lined.first), closeTo(-0.15 + 0.03, 0.002));
    expect(xOf(lined.last), closeTo(-0.1, 0.002));
  });

  test('left is left for who looks at the back', () {
    final hit = look(tshirt, Vector3(0, 0, -2), Vector3.zero());
    final [moved] = align(
      tshirt,
      [element('a', anchorOf(tshirt, hit))],
      AlignTo.left,
      heightOf: (element) => element.width,
    );
    expect(moved.anchor.position.x, greaterThan(0.12));
    expect(moved.anchor.part, 'back');
  });

  test('things snap to the middle, to each other and to the grid', () {
    Snapping snapping({bool isGridOn = false}) => Snapping(
          garment: tshirt,
          others: [element('a', frontAt(0.1, 0.09))],
          isGridOn: isGridOn,
        );
    final (middle, guides) = snapping().snap(frontAt(0.005, 0));
    expect(middle.position.x, closeTo(0, 1e-3));
    expect(guides.single.axis, 0);

    final (beside, both) = snapping().snap(frontAt(0.104, 0.086));
    expect(beside.position.x, closeTo(0.1, 1e-3));
    expect(beside.position.y, closeTo(0.09, 1e-3));
    expect(both, hasLength(2));

    final free = frontAt(0.061, 0.02);
    expect(snapping().snap(free).$2, isEmpty);
    final (onGrid, _) = snapping(isGridOn: true).snap(frontAt(0.055, 0.02));
    expect(onGrid.position.x, closeTo(0.05, 1e-3));
    expect(onGrid.position.y, closeTo(0.025, 1e-3));

    expect(Snapping.snapTurn(0.05), 0);
    expect(Snapping.snapTurn(0.3), 0.3);
  });
}
