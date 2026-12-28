import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/home/open_design.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/models/product.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

String nameOfDesign(SavedDesign design) => design.project == null
    ? 'Design'
    : Product.inStudio(design.project!.productId).name;

/// A saved design. Opens its picture, from where it can be edited.
class DesignCard extends StatelessWidget {
  const DesignCard({super.key, required this.design});

  final SavedDesign design;

  Future<void> _delete(BuildContext context) async {
    final designs = context.read<SavedDesignsModel>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this design?'),
        content: const Text('It can’t be brought back.'),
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
    );
    if (confirmed ?? false) await designs.remove(design);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => openPage(
        context,
        Builder(
          builder: (context) => SavedDesignScreen(
            image: design.image,
            onEdit: design.project == null
                ? null
                : () => continueDesign(context, design),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: AppColors.stage,
              child: Padding(
                padding: const EdgeInsets.all(Gaps.s),
                child: Image.memory(design.image, semanticLabel: 'Design'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nameOfDesign(design),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label,
                      ),
                      Text(
                        timeAgo(design.editedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.small.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete',
                  iconSize: 20,
                  color: AppColors.mutedText,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _delete(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
