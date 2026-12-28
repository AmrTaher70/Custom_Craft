import 'package:flutter/material.dart';

/// A product's picture, which fades in when it was not there at once.
class ProductPicture extends StatelessWidget {
  const ProductPicture(this.asset, {super.key});

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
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
