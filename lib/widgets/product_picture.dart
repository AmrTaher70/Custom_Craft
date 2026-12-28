import 'package:custom_craft/studio/catalog/catalog_files.dart';
import 'package:flutter/material.dart';

/// A product's picture, which fades in when it was not there at once.
class ProductPicture extends StatelessWidget {
  const ProductPicture(this.path, {super.key});

  /// See [CatalogFiles].
  final String path;

  @override
  Widget build(BuildContext context) {
    return Image(
      image: CatalogFiles.shared.picture(path),
      excludeFromSemantics: true,
      frameBuilder: (_, child, frame, isThere) => isThere
          ? child
          : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: child,
            ),
    );
  }
}
