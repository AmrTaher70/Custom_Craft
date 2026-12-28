import 'dart:typed_data';

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

typedef _Site = ({String name, String logo, String url});

const _searchSites = <_Site>[
  (
    name: 'Google Lens',
    logo: AssetsData.googleLensLogo,
    url: 'https://lens.google.com',
  ),
  (
    name: 'Shein',
    logo: AssetsData.sheIn,
    url: 'https://m.shein.com/pdsearch/hoodie/',
  ),
  (
    name: 'Bing',
    logo: AssetsData.bingLogo,
    url: 'https://www.bing.com/visualsearch',
  ),
];

const _printShops = <_Site>[
  (
    name: 'Print Let',
    logo: AssetsData.printLegLogo,
    url: 'https://www.instagram.com/direct/t/102436881156532?hl=en',
  ),
  (
    name: 'Print T-shirt',
    logo: AssetsData.printTshirtLogo,
    url: 'https://www.instagram.com/direct/t/102753431123691',
  ),
  (
    name: 'Design Kaf',
    logo: AssetsData.kafLogo,
    url: 'https://www.instagram.com/direct/t/102984774433894?hl=en',
  ),
];

/// A finished design, with places to find similar items or have it printed.
class SavedDesignScreen extends StatelessWidget {
  const SavedDesignScreen({
    super.key,
    required this.image,
    this.onEdit,
    this.onExport,
  });

  final Uint8List image;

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
                      child: Image.memory(image, semanticLabel: 'Your design'),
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
                child: const SingleChildScrollView(child: _FindAndPrint()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where to go with the design. Everything opens outside the app.
class _FindAndPrint extends StatelessWidget {
  const _FindAndPrint();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(Gaps.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Find similar designs', style: AppTextStyles.label),
          SizedBox(height: Gaps.s),
          _SiteRow(sites: _searchSites),
          SizedBox(height: Gaps.m),
          Text('Have it printed', style: AppTextStyles.label),
          Text(
            'Opens a chat with the store on Instagram.',
            style: AppTextStyles.small,
          ),
          SizedBox(height: Gaps.s),
          _SiteRow(sites: _printShops),
        ],
      ),
    );
  }
}

class _SiteRow extends StatelessWidget {
  const _SiteRow({required this.sites});

  final List<_Site> sites;

  Future<void> _open(BuildContext context, _Site site) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(site.url),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('Could not open ${site.url}: $error');
    }
    if (!opened && context.mounted) {
      showMessage(context, 'Could not open ${site.name}.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gaps.s,
      children: [
        for (final site in sites)
          Expanded(
            child: AppCard(
              onTap: () => _open(context, site),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        // Shein's logo is white.
                        color:
                            site.logo == AssetsData.sheIn ? Colors.black : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Image.asset(site.logo, excludeFromSemantics: true),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      site.name,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.icon,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
