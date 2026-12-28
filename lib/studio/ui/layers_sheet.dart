import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

IconData layerIconOf(ElementContent content) => switch (content) {
      TextContent() => Icons.text_fields_outlined,
      ImageContent() => Icons.photo_outlined,
      PictureContent(type: 'shape') => Icons.category_outlined,
      PictureContent() => Icons.insert_emoticon_outlined,
      DrawingContent() => Icons.draw_outlined,
      QrContent() => Icons.qr_code_2,
    };

enum _Action { rename, duplicate, ungroup, delete }

/// All elements, the topmost first. Here they are renamed, sorted, hidden,
/// locked and grouped.
class LayersSheet extends StatefulWidget {
  const LayersSheet({super.key, required this.studio});

  final StudioController studio;

  @override
  State<LayersSheet> createState() => _LayersSheetState();
}

class _LayersSheetState extends State<LayersSheet> {
  StudioModel get _model => widget.studio.model;

  /// The elements that become a group, while they are being chosen.
  Set<String>? _chosen;

  Future<void> _rename(DesignElement element) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(name: element.name),
    );
    if (name != null && name.trim().isNotEmpty) {
      _model.update(element.copyWith(name: name.trim()));
    }
  }

  void _run(_Action action, DesignElement element) {
    switch (action) {
      case _Action.rename:
        _rename(element);
      case _Action.duplicate:
        _model.select(element.id, alone: true);
        widget.studio.duplicateSelection();
      case _Action.ungroup:
        _model.ungroup(element.group!);
      case _Action.delete:
        _model.removeAll([element]);
    }
  }

  void _group() {
    final chosen = _chosen;
    if (chosen == null) {
      setState(() => _chosen = {});
    } else {
      if (chosen.length > 1) _model.group(chosen);
      setState(() => _chosen = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) {
        final elements = _model.design.elements.reversed.toList();
        final chosen = _chosen;
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: ToolAppBar(
            title: 'Layers',
            onDone: () => Navigator.pop(context),
          ),
          body: Column(
            children: [
              if (elements.length > 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          chosen == null
                              ? 'Drag a layer to move it up or down.'
                              : 'Choose the layers that belong together.',
                          style: AppTextStyles.small,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _group,
                        icon: const Icon(Icons.group_work_outlined),
                        label: Text(
                          switch (chosen?.length) {
                            null => 'Group',
                            < 2 => 'Cancel',
                            final count => 'Group $count',
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: elements.isEmpty
                    ? const Center(child: Text('Nothing on the product yet'))
                    : ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        padding: const EdgeInsets.fromLTRB(
                          Gaps.m,
                          0,
                          Gaps.m,
                          Gaps.l,
                        ),
                        itemCount: elements.length,
                        onReorder: (from, to) {
                          if (to > from) to--;
                          final last = elements.length - 1;
                          _model.reorder(last - from, last - to);
                        },
                        itemBuilder: (context, index) =>
                            _row(elements[index], index),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(DesignElement element, int index) {
    final chosen = _chosen;
    final isSelected =
        _model.selection.any((selected) => selected.id == element.id);
    final group = element.group;
    return Padding(
      key: ValueKey(element.id),
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: isSelected ? AppColors.tint : AppColors.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (chosen == null) {
              _model.select(element.id, alone: true);
            } else {
              setState(() {
                if (!chosen.remove(element.id)) chosen.add(element.id);
              });
            }
          },
          child: Row(
            children: [
              // Members of a group carry the same stripe.
              Container(
                width: 6,
                height: 52,
                color: group == null ? null : _colorOf(group),
              ),
              if (chosen != null)
                Checkbox(
                  value: chosen.contains(element.id),
                  onChanged: (_) => setState(() {
                    if (!chosen.remove(element.id)) chosen.add(element.id);
                  }),
                )
              else
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(
                      Icons.drag_handle,
                      color: AppColors.mutedText,
                      semanticLabel: 'Drag to reorder',
                    ),
                  ),
                ),
              Icon(
                layerIconOf(element.content),
                size: 20,
                color: AppColors.icon,
              ),
              const SizedBox(width: Gaps.s),
              Expanded(
                child: Text(
                  element.name,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(
                    color: element.visible ? null : AppColors.mutedText,
                  ),
                ),
              ),
              if (chosen == null) ..._buttons(element),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buttons(DesignElement element) => [
        IconButton(
          tooltip: element.visible ? 'Hide' : 'Show',
          icon: Icon(
            element.visible
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () =>
              _model.update(element.copyWith(visible: !element.visible)),
        ),
        IconButton(
          tooltip: element.locked ? 'Unlock' : 'Lock',
          icon: Icon(
            element.locked ? Icons.lock_outline : Icons.lock_open_outlined,
          ),
          onPressed: () =>
              _model.update(element.copyWith(locked: !element.locked)),
        ),
        PopupMenuButton<_Action>(
          tooltip: 'More for ${element.name}',
          onSelected: (action) => _run(action, element),
          itemBuilder: (_) => [
            const PopupMenuItem(value: _Action.rename, child: Text('Rename')),
            const PopupMenuItem(
              value: _Action.duplicate,
              child: Text('Duplicate'),
            ),
            if (element.group != null)
              const PopupMenuItem(
                value: _Action.ungroup,
                child: Text('Ungroup'),
              ),
            const PopupMenuItem(value: _Action.delete, child: Text('Delete')),
          ],
        ),
      ];

  static const _groupColors = [
    AppColors.orange,
    AppColors.sky,
    AppColors.yellow,
    AppColors.red,
    AppColors.primary,
  ];

  Color _colorOf(String group) {
    final groups = {
      for (final element in _model.design.elements)
        if (element.group case final group?) group,
    }.toList();
    return _groupColors[groups.indexOf(group) % _groupColors.length];
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.name});

  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Rename layer'),
        content: TextField(
          controller: _name,
          autofocus: true,
          maxLength: 40,
          onSubmitted: (name) => Navigator.pop(context, name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _name.text),
            child: const Text('Rename'),
          ),
        ],
      );
}
