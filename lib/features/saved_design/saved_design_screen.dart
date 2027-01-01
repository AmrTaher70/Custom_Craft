import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/printing/print_files_screen.dart';
import 'package:custom_craft/features/printing/print_shops_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/similar_products_screen.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';

/// A finished design, with places to find similar items or have it printed.
class SavedDesignScreen extends StatelessWidget {
  const SavedDesignScreen({
    super.key,
    required this.design,
    this.onEdit,
    this.onExport,
  });

  final DesignSubject design;

  /// Goes back to the editor. Null for pictures that can no longer be edited.
  final VoidCallback? onEdit;

  /// Makes pictures of all sides. Null for designs without a 3D model.
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageAppBar(
        title: 'Your design',
        leading: AppCloseButton(onPressed: () => backToHome(context)),
        action: onEdit == null
            ? null
            : AppBarButton(
                label: 'Edit',
                outlined: true,
                onPressed: onEdit,
              ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, page) => Column(
            children: [
              Expanded(
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Image.memory(
                        design.image,
                        semanticLabel: 'Your design',
                      ),
                    ),
                  ),
                ),
              ),
              if (onExport != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onExport,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Export pictures'),
                    ),
                  ),
                ),
              // Leaves room for the design when the text is large.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: page.maxHeight * 0.5),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Gaps.m),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NextStep(
                        icon: Icons.shopping_bag_outlined,
                        title: 'Find similar products online',
                        note: 'Real products from online shops',
                        onTap: () => openPage<void>(
                          context,
                          SimilarProductsScreen(design: design),
                        ),
                      ),
                      const SizedBox(height: Gaps.s),
                      _NextStep(
                        icon: Icons.storefront_outlined,
                        title: 'Find printing services near me',
                        note: 'Print shops around your city',
                        onTap: () => openPage<void>(
                          context,
                          PrintShopsScreen(design: design),
                        ),
                      ),
                      if (design.document != null) ...[
                        const SizedBox(height: Gaps.s),
                        _NextStep(
                          icon: Icons.file_present_outlined,
                          title: 'Prepare my print files',
                          note: 'Flat pictures for the print shop',
                          onTap: () => openPage<void>(
                            context,
                            PrintFilesScreen(design: design),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Something to do with the finished design, on a page of its own.
class _NextStep extends StatelessWidget {
  const _NextStep({
    required this.icon,
    required this.title,
    required this.note,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gaps.m, vertical: 12),
        child: Row(
          spacing: Gaps.m,
          children: [
            Icon(icon, color: AppColors.primary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.label),
                  Text(note, style: AppTextStyles.small),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
          ],
        ),
      ),
    );
  }
}
