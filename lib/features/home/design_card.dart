import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/home/design_menu.dart';
import 'package:custom_craft/features/home/open_design.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// What [design] looks like, or its product when there is no picture yet.
class DesignPicture extends StatelessWidget {
  const DesignPicture({super.key, required this.design});

  final SavedDesign design;

  @override
  Widget build(BuildContext context) => switch (design.image) {
        final image? => Image.memory(
            image,
            // Not larger than it is shown, which makes long lists lighter.
            cacheHeight: (240 * MediaQuery.devicePixelRatioOf(context)).round(),
            excludeFromSemantics: true,
          ),
        null => Image.asset(
            design.product?.picture ?? AssetsData.logo,
            excludeFromSemantics: true,
          ),
      };
}

/// A saved design. Opens its picture, from where it can be edited.
class DesignCard extends StatelessWidget {
  const DesignCard({super.key, required this.design});

  final SavedDesign design;

  void _open(BuildContext context) {
    final image = design.image;
    if (image == null) {
      continueDesign(context, design);
      return;
    }
    openPage(
      context,
      WideBuilder(
        builder: (context) => SavedDesignScreen(
          design: DesignSubject(
            image: image,
            product: design.product,
            color: design.project?.color,
            name: design.name,
            document: design.project,
            loadPhotos: () =>
                context.read<SavedDesignsModel>().photosOf(design),
          ),
          onEdit: design.project == null
              ? null
              : () => continueDesign(context, design),
          onExport: design.project == null
              ? null
              : () => continueDesign(context, design, toExport: true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => _open(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: AppColors.stage,
              child: Padding(
                padding: const EdgeInsets.all(Gaps.s),
                child: DesignPicture(design: design),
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
                        design.name,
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
                DesignMenu(design: design),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
