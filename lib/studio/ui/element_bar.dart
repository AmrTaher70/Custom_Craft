import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/studio_tools.dart';
import 'package:flutter/material.dart';

/// The elements of the design, and what can be done with the selected one.
class ElementBar extends StatelessWidget {
  const ElementBar({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    final model = studio.model;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final selected = model.selected;
        return Column(
          children: [
            if (selected != null) _Actions(studio: studio, element: selected),
            if (model.design.elements.isNotEmpty) _Layers(model: model),
          ],
        );
      },
    );
  }
}

class _Layers extends StatelessWidget {
  const _Layers({required this.model});

  final StudioModel model;

  static IconData _iconOf(ElementContent content) => switch (content) {
        TextContent() => Icons.text_fields_outlined,
        ImageContent() => Icons.photo_outlined,
        PictureContent(type: 'shape') => Icons.circle_outlined,
        PictureContent() => Icons.insert_emoticon_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      color: AppColors.card,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          // The topmost element comes first.
          for (final element in model.design.elements.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                showCheckmark: false,
                avatar: Icon(
                  _iconOf(element.content),
                  size: 18,
                  color: element.id == model.selected?.id
                      ? Colors.white
                      : AppColors.icon,
                ),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(element.name, overflow: TextOverflow.ellipsis),
                ),
                selected: element.id == model.selected?.id,
                onSelected: (isSelected) =>
                    model.select(isSelected ? element.id : null),
              ),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.studio, required this.element});

  final StudioController studio;
  final DesignElement element;

  static const _turn = math.pi / 12;

  void _duplicate() {
    final (right, up) = element.anchor.axes;
    final moved = studio.garment.nearest(
      element.anchor,
      (right - up) * math.min(0.04, element.width / 3),
    );
    studio.model.duplicate(element, moved);
  }

  @override
  Widget build(BuildContext context) {
    final model = studio.model;
    final isSoaked = element.print == PrintLook.fabric;
    final actions = <(String, IconData, VoidCallback?)>[
      (
        'Edit',
        Icons.edit_outlined,
        element.content is ImageContent
            ? null
            : () => editElement(context, studio, element),
      ),
      (
        'Smaller',
        Icons.zoom_in_map,
        () => model.update(element.copyWith(width: element.width / 1.15)),
      ),
      (
        'Larger',
        Icons.zoom_out_map,
        () => model.update(element.copyWith(width: element.width * 1.15)),
      ),
      (
        'Turn left',
        Icons.rotate_left,
        () => model
            .update(element.copyWith(anchor: element.anchor.turned(_turn))),
      ),
      (
        'Turn right',
        Icons.rotate_right,
        () => model
            .update(element.copyWith(anchor: element.anchor.turned(-_turn))),
      ),
      (
        isSoaked ? 'In fabric' : 'Flat print',
        isSoaked ? Icons.texture : Icons.layers_outlined,
        () => model.update(
              element.copyWith(
                print: isSoaked ? PrintLook.flat : PrintLook.fabric,
              ),
            ),
      ),
      ('Copy', Icons.copy_outlined, _duplicate),
      (
        'Forward',
        Icons.flip_to_front,
        model.canMove(element, 1) ? () => model.moveLayer(element, 1) : null,
      ),
      (
        'Backward',
        Icons.flip_to_back,
        model.canMove(element, -1) ? () => model.moveLayer(element, -1) : null,
      ),
    ];
    return Container(
      height: 60,
      color: AppColors.card,
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              children: [
                for (final (label, icon, onTap) in actions)
                  if (label != 'Edit' || onTap != null)
                    _button(label, icon, onTap),
              ],
            ),
          ),
          const VerticalDivider(width: 1, indent: 10, endIndent: 10),
          _button(
            'Delete',
            Icons.delete_outline,
            () => model.remove(element),
            color: AppColors.red,
          ),
        ],
      ),
    );
  }

  Widget _button(
    String label,
    IconData icon,
    VoidCallback? onTap, {
    Color color = AppColors.icon,
  }) {
    final shade = onTap == null ? AppColors.mutedText : color;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 58),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 24, color: shade),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: shade)),
          ],
        ),
      ),
    );
  }
}
