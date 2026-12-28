import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/widgets/product_picture.dart';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

/// Stands in for the 3D model while it loads, in the same place and size.
class EntrancePicture extends StatelessWidget {
  const EntrancePicture({super.key, required this.style});

  final ProductStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final size = constraints.biggest;
        double distance(Size size) => StudioView(
                StudioCamera.entrance, size, Vector3.zero(), style.extent)
            .distance;
        // The picture was taken in a square view. A camera that has to stand
        // further away sees the product smaller.
        final side =
            size.height * distance(const Size.square(1)) / distance(size);
        return OverflowBox(
          minWidth: side,
          maxWidth: side,
          minHeight: side,
          maxHeight: side,
          child: ProductPicture(style.entrancePicture),
        );
      },
    );
  }
}
