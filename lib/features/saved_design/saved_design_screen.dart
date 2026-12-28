import 'dart:typed_data';

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/widgets/app_bars.dart';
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
        title: 'Your Design',
        leading: AppCloseButton(onPressed: () => backToHome(context)),
        action: onEdit == null
            ? null
            : AppBarButton(
                label: 'Edit',
                outlined: true,
                onPressed: onEdit,
              ),
      ),
      body: Column(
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
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton.icon(
                onPressed: onExport,
                icon: const Icon(Icons.download_rounded),
                label: const Text('Export pictures'),
              ),
            ),
          const _FindAndPrintPanel(),
        ],
      ),
    );
  }
}

class _FindAndPrintPanel extends StatelessWidget {
  const _FindAndPrintPanel();

  @override
  Widget build(BuildContext context) {
    const hint = TextStyle(fontSize: 16, color: AppColors.mutedText);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(5),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
        color: AppColors.card,
      ),
      child: const Column(
        children: [
          Text(
            'Search for similar design with',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 4),
          Text(
            'Discover personalized styles effortlessly',
            textAlign: TextAlign.center,
            style: hint,
          ),
          SizedBox(height: 12),
          _SiteRow(sites: _searchSites),
          SizedBox(height: 16),
          Text(
            'Or print your design with one of these Instagram stores',
            textAlign: TextAlign.center,
            style: hint,
          ),
          SizedBox(height: 12),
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
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final site in sites)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Tooltip(
              message: site.name,
              child: Material(
                // Shein's logo is white.
                color:
                    site.logo == AssetsData.sheIn ? Colors.black : Colors.white,
                borderRadius: BorderRadius.circular(8),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _open(context, site),
                  child: SizedBox.square(
                    dimension: 44,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Image.asset(site.logo),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
