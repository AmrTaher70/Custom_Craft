import 'package:custom_craft/models/design_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The product with its layers. This is exactly what gets saved.
class DesignCanvas extends StatelessWidget {
  const DesignCanvas({
    super.key,
    required this.boundaryKey,
    required this.design,
    required this.side,
  });

  static const size = Size(343, 407);

  final Key boundaryKey;
  final DesignModel design;
  final int side;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: boundaryKey,
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              design.product.sides[side],
              color: design.productColor,
              colorBlendMode: BlendMode.modulate,
            ),
            for (final layer in design.layers)
              // Only the active layer takes touches, so any layer can be moved
              // even when another one covers it.
              IgnorePointer(
                key: ValueKey(layer),
                ignoring: layer != design.activeLayer,
                child: InteractiveViewer(
                  transformationController: design.positionOf(layer),
                  boundaryMargin: EdgeInsets.symmetric(
                    horizontal: size.width / 2,
                    vertical: size.height / 2,
                  ),
                  minScale: 0.3,
                  maxScale: 3,
                  child: Center(
                    child: SizedBox(
                      width: 143,
                      child: LayerContent(design: design, layer: layer),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What a layer looks like, on the product and in the layer strip.
class LayerContent extends StatelessWidget {
  const LayerContent({super.key, required this.design, required this.layer});

  final DesignModel design;
  final DesignLayer layer;

  @override
  Widget build(BuildContext context) {
    return switch (layer) {
      DesignLayer.shape => Image.asset(
          design.shape!,
          color: design.shapeColor,
          colorBlendMode: BlendMode.modulate,
        ),
      DesignLayer.icon => Image.asset(
          design.icon!,
          color: design.iconColor,
          colorBlendMode: BlendMode.modulate,
        ),
      DesignLayer.photo => Image.memory(design.photo!),
      DesignLayer.aiImage => ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Image.memory(design.aiImage!),
        ),
      DesignLayer.text => Text(
          design.text,
          textAlign: design.textAlign,
          style: GoogleFonts.getFont(
            design.font,
            fontSize: 20,
            color: design.textColor,
          ),
        ),
    };
  }
}
