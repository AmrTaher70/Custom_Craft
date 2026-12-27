import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/design_canvas.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:flutter/material.dart';

/// The layers in use. Tapping one makes it the layer that moves.
class LayerStrip extends StatelessWidget {
  const LayerStrip({super.key, required this.design});

  final DesignModel design;

  @override
  Widget build(BuildContext context) {
    final layers = design.layers;
    return Container(
      height: 84,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Icon(Icons.layers_outlined, size: 28),
          ),
          Expanded(
            child: layers.isEmpty
                ? const Text(
                    'Add something with the tools below',
                    style: TextStyle(color: AppColors.mutedText),
                  )
                : ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final layer in layers)
                        _LayerThumbnail(design: design, layer: layer),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _LayerThumbnail extends StatelessWidget {
  const _LayerThumbnail({required this.design, required this.layer});

  final DesignModel design;
  final DesignLayer layer;

  @override
  Widget build(BuildContext context) {
    final isActive = layer == design.activeLayer;
    return SizedBox(
      width: 76,
      child: Stack(
        children: [
          Center(
            child: Semantics(
              button: true,
              selected: isActive,
              label: 'Move ${layer.name}',
              child: GestureDetector(
                onTap: () => design.selectLayer(layer),
                child: Container(
                  height: 60,
                  width: 60,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    // Dark enough to see white text and icons.
                    color: const Color(0xffB0B0B0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      width: 2,
                      color: isActive ? AppColors.primary : Colors.transparent,
                    ),
                  ),
                  child: FittedBox(
                    child: LayerContent(design: design, layer: layer),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topLeft,
            child: IconButton(
              tooltip: 'Remove ${layer.name}',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 30, height: 30),
              icon: const Icon(Icons.cancel, color: Colors.red, size: 18),
              onPressed: () => design.removeLayer(layer),
            ),
          ),
        ],
      ),
    );
  }
}
