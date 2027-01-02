import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/core/color_names.dart';
import 'package:custom_craft/features/shopping/design_look.dart';
import 'package:custom_craft/features/shopping/lab_color.dart';

/// How far the print on the photo of a product has the colors of a design. It
/// is measured, because the AI calls a turquoise dragon similar to a red one.
class ColorMatch {
  const ColorMatch({
    required this.score,
    required this.shared,
    required this.isColorful,
    required this.hasOneTint,
    required this.cloth,
  });

  /// 1 if it has all colors of the design. Below 0 if others prevail, and 0
  /// without a print. The
  /// limits were set with the designs in tool/similar_cases.
  final double score;
  bool get isStrong => score >= 0.3;

  /// Enough together with the opinion of the AI. Not for a design of one tint,
  /// where only that one counts.
  bool get isPossible => score >= 0.2 && !hasOneTint;
  bool get isWrong => score <= 0;

  final bool hasOneTint;

  /// The colors in the photo that are like those of the design.
  final List<ui.Color> shared;

  /// Whether both are full of different bright colors.
  final bool isColorful;

  /// The color of the product itself.
  final ui.Color cloth;

  /// Only what can be seen in the photo, and only if it is most of the design.
  String? get reason {
    if (score < 0.5) return null;
    if (isColorful) return 'Similar bright, colorful print';
    final names = {for (final color in shared) colorName(color).toLowerCase()};
    return switch (names.take(3).toList()) {
      [] => null,
      [final one] => 'Similar $one print',
      [...final first, final last] => 'Similar ${first.join(', ')} and $last '
          'colors',
    };
  }

  bool hasCloth(ui.Color color) =>
      _distance(LabColor.of(cloth), LabColor.of(color)) < 14;
}

const _mostSide = 128.0;

/// Measures [photo], the front of a product somewhere in the middle.
Future<ColorMatch> matchColors(List<InkColor> design, ui.Image photo) async {
  final scale = math.min(1.0, _mostSide / math.max(photo.width, photo.height));
  final width = (photo.width * scale).round();
  final height = (photo.height * scale).round();
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xffffffff), ui.BlendMode.src)
    ..drawImageRect(
      photo,
      ui.Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final recording = recorder.endRecording();
  final small = await recording.toImage(width, height);
  recording.dispose();
  final pixels = (await small.toByteData())!.buffer.asUint8List();
  small.dispose();
  return matchPixels(design, pixels, width, height);
}

/// The same for the four bytes of each pixel.
ColorMatch matchPixels(
  List<InkColor> design,
  Uint8List rgba,
  int width,
  int height,
) {
  final middle = <int>[
    for (var y = (height * 0.2).toInt(); y < (height * 0.75).toInt(); y++)
      for (var x = (width * 0.27).toInt(); x < (width * 0.73).toInt(); x++)
        (y * width + x) * 4,
  ];
  final cloth = _groups(rgba, middle).first;
  // Light and shadow change the cloth, but hardly its tint.
  final print = [
    for (final i in middle)
      if (_distance(
            LabColor(rgba[i], rgba[i + 1], rgba[i + 2]),
            cloth.lab,
            lightness: 0.55,
          ) >
          17)
        i,
  ];
  if (print.length < 15 || design.isEmpty) {
    return ColorMatch(
      score: 0,
      shared: const [],
      isColorful: false,
      hasOneTint: false,
      cloth: cloth.color,
    );
  }
  final found = [
    for (final group in _groups(rgba, print))
      (lab: group.lab, color: group.color, share: group.count / print.length),
  ];
  final wanted = [
    for (final ink in design)
      if (ink.share >= 0.06)
        (color: ink.color, lab: LabColor.of(ink.color), share: ink.share),
  ];
  final all = wanted.fold(0.0, (sum, ink) => sum + ink.share);
  final shared = <ui.Color>[];
  var score = 0.0;
  for (final ink in wanted) {
    var best = 0.0;
    ui.Color? like;
    for (final (:lab, :color, :share) in found) {
      final near = (1 - (_distance(ink.lab, lab) - 14) / 26).clamp(0.0, 1.0);
      // A quarter of what the design has of it is enough.
      // Gray is no kind of teal, however dark both are.
      final tint = ink.lab.chroma > 12 && lab.chroma < 6 ? 0.5 : 1;
      final fits = near * tint * math.min(1, share / (0.25 * ink.share));
      if (fits > best) (best, like) = (fits, color);
    }
    if (best > 0.5) shared.add(like!);
    score += ink.share / all * best;
  }
  final bright = found
      .where((group) => group.share > 0.05 && group.lab.chroma > 25)
      .length;
  final isColorful = _isColorful(design) && bright >= 3;
  if (isColorful) {
    score = math.min(1, score + 0.2 * (bright - 2));
  } else {
    final others = found
        .where(
          (group) =>
              group.lab.chroma > 22 &&
              wanted.every((ink) => _distance(ink.lab, group.lab) > 34),
        )
        .fold(0.0, (sum, group) => sum + group.share);
    score -= 0.6 * others;
  }
  return ColorMatch(
    score: score,
    shared: shared,
    isColorful: isColorful,
    hasOneTint: wanted.length == 1 && wanted.single.lab.chroma > 10,
    cloth: cloth.color,
  );
}

/// Whether bright colors from all around the color circle are in it. Then it
/// matters that a product is as colorful, and not which colors it has.
bool _isColorful(List<InkColor> design) {
  final hues = [
    for (final ink in design)
      if (LabColor.of(ink.color) case final lab when lab.chroma > 35) lab.hue,
  ]..sort();
  if (hues.length < 3) return false;
  return hues.indexed.every((one) {
    final next = hues[(one.$1 + 1) % hues.length];
    return (next - one.$2) % 360 < 220;
  });
}

/// The eye forgives a difference in lightness more than one in color.
double _distance(LabColor a, LabColor b, {double lightness = 0.6}) => math.sqrt(
      math.pow(lightness * (a.l - b.l), 2) +
          math.pow(a.a - b.a, 2) +
          math.pow(a.b - b.b, 2),
    );

typedef _Group = ({LabColor lab, ui.Color color, int count});

/// Puts pixels that look alike together, the largest group first. [places] are
/// where they begin in [rgba].
List<_Group> _groups(Uint8List rgba, List<int> places) {
  final boxes = <int, List<int>>{};
  for (final i in places) {
    final (r, g, b) = (rgba[i], rgba[i + 1], rgba[i + 2]);
    final box =
        boxes[(r ~/ 20 * 400) + (g ~/ 20 * 20) + b ~/ 20] ??= [0, 0, 0, 0];
    box[0] += r;
    box[1] += g;
    box[2] += b;
    box[3]++;
  }
  final sorted = boxes.values.toList()..sort((a, b) => b[3].compareTo(a[3]));
  final groups = <_Group>[];
  for (final [r, g, b, count] in sorted) {
    final lab = LabColor(r / count, g / count, b / count);
    var nearest = -1;
    var least = 22.0;
    for (final (i, group) in groups.indexed) {
      final distance = _distance(group.lab, lab, lightness: 1);
      if (distance < least) (nearest, least) = (i, distance);
    }
    if (nearest < 0) {
      groups.add(
        (
          lab: lab,
          color: ui.Color.fromARGB(255, r ~/ count, g ~/ count, b ~/ count),
          count: count,
        ),
      );
    } else {
      final (lab: first, :color, count: old) = groups[nearest];
      groups[nearest] = (lab: first, color: color, count: old + count);
    }
  }
  return groups..sort((a, b) => b.count.compareTo(a.count));
}
