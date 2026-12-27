import 'package:flutter/material.dart';

/// A picture from the app, coloured with [color] while keeping its shading.
///
/// `Image.color` does the same, but on Android it can leave thin lines along
/// the edges of see-through pictures.
class TintedPicture extends StatelessWidget {
  const TintedPicture(this.asset, {super.key, this.color});

  final String asset;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final picture = Image.asset(asset);
    final color = this.color;
    if (color == null) return picture;
    return ColorFiltered(colorFilter: _multiplyBy(color), child: picture);
  }

  static ColorFilter _multiplyBy(Color color) {
    // Color's newer r, g, b and a need a later Flutter than the web app does.
    // ignore: deprecated_member_use
    final value = color.value;
    double channel(int shift) => ((value >> shift) & 0xFF) / 255;
    return ColorFilter.matrix([
      channel(16), 0, 0, 0, 0, //
      0, channel(8), 0, 0, 0, //
      0, 0, channel(0), 0, 0, //
      0, 0, 0, channel(24), 0, //
    ]);
  }
}
