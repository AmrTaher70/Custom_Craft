import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/features/printing/prepared_print.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/search_picture.dart';
import 'package:custom_craft/core/color_names.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/model/json_values.dart';
import 'package:custom_craft/studio/surface/print_files.dart';
import 'package:flutter/foundation.dart';

/// What the search is given of a design. The product and its print are kept
/// apart, so that nobody takes the color of the cloth for that of the print.
class DesignLook {
  const DesignLook({required this.whole, this.artwork, this.colors = const []});

  /// The product with its print, on white.
  final Uint8List whole;

  /// The print alone and flat, on the color of the cloth. Null for old designs
  /// that are only a picture, and for a product without a print.
  final Uint8List? artwork;

  /// The colors of the print, measured from its pixels. The largest comes first.
  final List<InkColor> colors;

  static const _artworkSide = 448;

  static Future<DesignLook> of(DesignSubject design) async {
    final whole = await searchPicture(design.image);
    if (design.document == null) return DesignLook(whole: whole);
    try {
      final files = (await PreparedPrint.of(design)).files;
      if (files.areas.isEmpty) return DesignLook(whole: whole);
      double sizeOf(PrintArea area) => area.bounds.width * area.bounds.height;
      // What is on the back can be the main print.
      final main = files.areas.reduce((a, b) => sizeOf(b) > sizeOf(a) ? b : a);
      final side = main.bounds.longestSide;
      final print = await files.draw(
        main,
        _artworkSide * 0.86 * main.bounds.width / side,
      );
      try {
        final pixels = (await print.toByteData())!.buffer.asUint8List();
        return DesignLook(
          whole: whole,
          artwork: await _onCloth(print, files.design.color),
          colors: inkColors(pixels),
        );
      } finally {
        print.dispose();
      }
    } catch (error) {
      // The picture of the product is enough to search, only less exact.
      debugPrint('Could not draw the print for the search: $error');
      return DesignLook(whole: whole);
    }
  }

  static Future<Uint8List> _onCloth(ui.Image print, ui.Color cloth) async {
    final edge = math.max(print.width, print.height) * 0.08;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawColor(cloth, ui.BlendMode.src)
      ..drawImage(print, ui.Offset(edge, edge), ui.Paint());
    final recording = recorder.endRecording();
    final image = await recording.toImage(
      (print.width + edge * 2).round(),
      (print.height + edge * 2).round(),
    );
    recording.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png!.buffer.asUint8List();
  }

  /// For the search, with [design]'s names for the product and its color.
  ShopDesign forShops(DesignSubject design) => ShopDesign(
        whole: whole,
        artwork: artwork,
        product: design.product?.shopping.words ?? 'product',
        cloth: design.color == null ? '' : colorName(design.color!),
        colors: [
          for (final InkColor(:color, :share) in colors)
            {'hex': colorToHex(color), 'share': shortNumber(share)},
        ],
      );
}

class InkColor {
  const InkColor(this.color, this.share);

  final ui.Color color;

  /// Of everything that is printed, from 0 to 1.
  final double share;
}

/// The colors in a picture of four bytes for each pixel, with alpha last. What
/// is see-through does not count, and shades that look alike are one color.
List<InkColor> inkColors(Uint8List rgba) {
  const most = 5;
  const least = 0.04;
  final boxes = <int, List<double>>{};
  var all = 0.0;
  for (var i = 0; i < rgba.length; i += 4) {
    final alpha = rgba[i + 3];
    if (alpha < 40) continue;
    // The engine multiplies the colors with their alpha.
    double at(int k) => math.min(255, rgba[i + k] * 255 / alpha);
    final (r, g, b) = (at(0), at(1), at(2));
    final key = r ~/ 24 << 8 | g ~/ 24 << 4 | b ~/ 24;
    final box = boxes[key] ??= [0, 0, 0, 0];
    final weight = alpha / 255;
    box[0] += r * weight;
    box[1] += g * weight;
    box[2] += b * weight;
    box[3] += weight;
    all += weight;
  }
  if (all == 0) return const [];
  final sorted = boxes.values.toList()..sort((a, b) => b[3].compareTo(a[3]));
  final groups = <({List<double> lab, List<double> sum})>[];
  for (final box in sorted) {
    final lab = _lab(box[0] / box[3], box[1] / box[3], box[2] / box[3]);
    final near = groups.where((group) => _distance(group.lab, lab) < 26);
    if (near.isEmpty) {
      groups.add((lab: lab, sum: [...box]));
    } else {
      final sum = near
          .reduce(
            (a, b) => _distance(b.lab, lab) < _distance(a.lab, lab) ? b : a,
          )
          .sum;
      for (var k = 0; k < 4; k++) {
        sum[k] += box[k];
      }
    }
  }
  groups.sort((a, b) => b.sum[3].compareTo(a.sum[3]));
  return [
    for (final (:lab, :sum) in groups.take(most))
      if (lab.isNotEmpty && sum[3] / all >= least)
        InkColor(
          ui.Color.fromARGB(
            255,
            (sum[0] / sum[3]).round(),
            (sum[1] / sum[3]).round(),
            (sum[2] / sum[3]).round(),
          ),
          sum[3] / all,
        ),
  ];
}

double _distance(List<double> a, List<double> b) => math.sqrt(
      [for (var k = 0; k < 3; k++) (a[k] - b[k]) * (a[k] - b[k])]
          .reduce((a, b) => a + b),
    );

/// CIELAB, where distances are about as large as the eye sees them.
List<double> _lab(double r, double g, double b) {
  double linear(double value) {
    final v = value / 255;
    return v <= 0.04045
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  double bend(double t) =>
      t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
  final (lr, lg, lb) = (linear(r), linear(g), linear(b));
  final x = bend((0.4124 * lr + 0.3576 * lg + 0.1805 * lb) / 0.95047);
  final y = bend(0.2126 * lr + 0.7152 * lg + 0.0722 * lb);
  final z = bend((0.0193 * lr + 0.1192 * lg + 0.9505 * lb) / 1.08883);
  return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
}
