import 'package:custom_craft/studio/catalog/catalog_files.dart';
import 'package:flutter/material.dart';

/// A picture from the app, coloured with [color] while keeping its shading.
///
/// `Image.color` does the same, but on Android it can leave thin lines along
/// the edges of see-through pictures.
class TintedPicture extends StatelessWidget {
  const TintedPicture(this.asset, {super.key, this.color, this.grey = 255})
      : isFlat = false;

  /// A shape of one colour. It gets exactly [color], whatever it had before.
  const TintedPicture.flat(this.asset, {super.key, this.color})
      : isFlat = true,
        grey = 255;

  final String asset;
  final Color? color;

  /// The brightness in the picture, from 0 to 255, that becomes exactly
  /// [color]. What is brighter becomes lighter, what is darker becomes shade.
  final int grey;
  final bool isFlat;

  @override
  Widget build(BuildContext context) {
    final picture = Image(image: CatalogFiles.shared.picture(asset));
    final color = this.color;
    if (color == null) return picture;
    return ColorFiltered(
      colorFilter: isFlat ? _replaceBy(color) : _multiplyBy(color, grey),
      child: picture,
    );
  }

  static ColorFilter _replaceBy(Color color) => ColorFilter.matrix([
        0, 0, 0, 0, color.r * 255, //
        0, 0, 0, 0, color.g * 255, //
        0, 0, 0, 0, color.b * 255, //
        0, 0, 0, color.a, 0, //
      ]);

  static ColorFilter _multiplyBy(Color color, int grey) {
    final lift = 255 / grey;
    return ColorFilter.matrix([
      color.r * lift, 0, 0, 0, 0, //
      0, color.g * lift, 0, 0, 0, //
      0, 0, color.b * lift, 0, 0, //
      0, 0, 0, color.a, 0, //
    ]);
  }
}
