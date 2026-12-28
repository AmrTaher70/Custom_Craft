import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/home/open_design.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/widgets/name_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

enum _Action {
  rename('Rename', Icons.edit_outlined),
  duplicate('Duplicate', Icons.copy_outlined),
  move('Move to folder', Icons.folder_outlined),
  export('Export pictures', Icons.file_download_outlined),
  delete('Delete', Icons.delete_outline_rounded);

  const _Action(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// What can be done with a saved design without opening it.
class DesignMenu extends StatelessWidget {
  const DesignMenu({super.key, required this.design});

  final SavedDesign design;

  Future<void> _run(BuildContext context, _Action action) async {
    final designs = context.read<SavedDesignsModel>();
    var isStored = true;
    switch (action) {
      case _Action.rename:
        final name = await askName(
          context,
          title: 'Rename design',
          action: 'Rename',
          name: design.name,
        );
        if (name != null) isStored = await designs.rename(design, name);
      case _Action.duplicate:
        isStored = await designs.duplicate(design);
      case _Action.move:
        final choice = await _chooseFolder(context, designs);
        if (choice != null) isStored = await designs.move(design, choice.$1);
      case _Action.export:
        await continueDesign(context, design, toExport: true);
      case _Action.delete:
        final isSure = await askToDelete(
          context,
          title: 'Delete “${design.name}”?',
          note: 'It can’t be brought back.',
        );
        if (isSure) await designs.remove(design);
    }
    if (!isStored && context.mounted) {
      showMessage(context, 'This could not be stored on your device.');
    }
  }

  /// The chosen folder, which is null for "no folder". Null as a whole when
  /// nothing was chosen.
  Future<(String?,)?> _chooseFolder(
    BuildContext context,
    SavedDesignsModel designs,
  ) async {
    final choice = await showDialog<Object>(
      context: context,
      builder: (dialogContext) {
        Widget option(String? folder, IconData icon) => ListTile(
              leading: Icon(icon),
              title: Text(folder ?? 'No folder'),
              trailing:
                  folder == design.folder ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(dialogContext, (folder,)),
            );
        return AlertDialog(
          title: const Text('Move to folder'),
          contentPadding: const EdgeInsets.symmetric(vertical: Gaps.s),
          content: SizedBox(
            width: 320,
            child: ListView(
              shrinkWrap: true,
              children: [
                option(null, Icons.folder_off_outlined),
                for (final folder in designs.folders)
                  option(folder, Icons.folder_outlined),
                ListTile(
                  leading: const Icon(Icons.create_new_folder_outlined),
                  title: const Text('New folder'),
                  onTap: () => Navigator.pop(dialogContext, 'new'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice is (String?,)) return choice;
    if (choice == null || !context.mounted) return null;
    final name = await askName(context, title: 'New folder', action: 'Create');
    if (name == null) return null;
    await designs.addFolder(name);
    return (name,);
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_Action>(
      tooltip: 'More',
      icon: const Icon(Icons.more_vert_rounded, color: AppColors.mutedText),
      onSelected: (action) => _run(context, action),
      itemBuilder: (_) => [
        for (final action in _Action.values)
          if (action != _Action.export || design.project != null)
            PopupMenuItem(
              value: action,
              child: Row(
                children: [
                  Icon(
                    action.icon,
                    size: 20,
                    color: action == _Action.delete
                        ? AppColors.red
                        : AppColors.icon,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    action.label,
                    style: action == _Action.delete
                        ? const TextStyle(color: AppColors.red)
                        : null,
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

Future<bool> askToDelete(
  BuildContext context, {
  required String title,
  required String note,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(note),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;
