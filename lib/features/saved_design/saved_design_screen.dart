import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/shopping/design_subject.dart';
import 'package:custom_craft/features/shopping/similar_products_screen.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:custom_craft/widgets/site_row.dart';
import 'package:flutter/material.dart';

const _printShops = <Site>[
  (
    name: 'Print Let',
    logo: AssetsData.printLegLogo,
    url: 'https://www.instagram.com/direct/t/102436881156532?hl=en',
    isLogoWhite: false,
  ),
  (
    name: 'Print T-shirt',
    logo: AssetsData.printTshirtLogo,
    url: 'https://www.instagram.com/direct/t/102753431123691',
    isLogoWhite: false,
  ),
  (
    name: 'Design Kaf',
    logo: AssetsData.kafLogo,
    url: 'https://www.instagram.com/direct/t/102984774433894?hl=en',
    isLogoWhite: false,
  ),
];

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
                      const SizedBox(height: Gaps.m),
                      const _PrintShops(),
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

/// Shops that print designs. Opens outside the app.
class _PrintShops extends StatelessWidget {
  const _PrintShops();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Have it printed', style: AppTextStyles.label),
        Text(
          'Opens a chat with the store on Instagram.',
          style: AppTextStyles.small,
        ),
        SizedBox(height: Gaps.s),
        SiteRow(sites: _printShops),
      ],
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
        padding: const EdgeInsets.all(Gaps.m),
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
