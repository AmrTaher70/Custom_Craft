import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/ui/adjust_sheet.dart';
import 'package:custom_craft/studio/ui/layers_sheet.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/studio_tools.dart';
import 'package:custom_craft/studio/ui/tool_sheet.dart';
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
            if (model.design.elements.isNotEmpty) _Layers(studio: studio),
          ],
        );
      },
    );
  }
}

class _Layers extends StatelessWidget {
  const _Layers({required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    final model = studio.model;
    return Container(
      height: 48,
      color: AppColors.card,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ActionChip(
              avatar: const Icon(
                Icons.layers_outlined,
                size: 18,
                color: AppColors.icon,
              ),
              label: const Text('Layers'),
              onPressed: () => openLowTool(
                context,
                studio,
                (_) => LayersSheet(studio: studio),
              ),
            ),
          ),
          // The topmost element comes first.
          for (final element in model.design.elements.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                showCheckmark: false,
                avatar: Icon(
                  element.visible
                      ? layerIconOf(element.content)
                      : Icons.visibility_off_outlined,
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
                    model.select(isSelected ? element.id : null, alone: true),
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

  @override
  Widget build(BuildContext context) {
    final model = studio.model;
    final selection = model.selection;
    final isGroup = selection.length > 1;
    final actions = <(String, IconData, VoidCallback)>[
      if (element.locked)
        (
          'Unlock',
          Icons.lock_open_outlined,
          () => model.update(element.copyWith(locked: false)),
        )
      else ...[
        if (!isGroup && element.content is! ImageContent)
          (
            'Edit',
            Icons.edit_outlined,
            () => editElement(context, studio, element),
          ),
        (
          'Adjust',
          Icons.tune,
          () => openLowTool(
                context,
                studio,
                (_) => AdjustSheet(studio: studio),
              ),
        ),
        ('Smaller', Icons.zoom_in_map, () => studio.scaleSelection(1 / 1.15)),
        ('Larger', Icons.zoom_out_map, () => studio.scaleSelection(1.15)),
        ('Turn left', Icons.rotate_left, () => studio.turnSelection(_turn)),
        ('Turn right', Icons.rotate_right, () => studio.turnSelection(-_turn)),
        ('Copy', Icons.copy_outlined, studio.duplicateSelection),
        if (isGroup)
          (
            'Ungroup',
            Icons.group_work_outlined,
            () => model.ungroup(element.group!),
          ),
      ],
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
                  _button(label, icon, onTap),
              ],
            ),
          ),
          if (!element.locked) ...[
            const VerticalDivider(width: 1, indent: 10, endIndent: 10),
            _button(
              'Delete',
              Icons.delete_outline,
              () => model.removeAll(selection),
              color: AppColors.red,
            ),
          ],
        ],
      ),
    );
  }

  Widget _button(
    String label,
    IconData icon,
    VoidCallback onTap, {
    Color color = AppColors.icon,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 58),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
      ),
    );
  }
}
