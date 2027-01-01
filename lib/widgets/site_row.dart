import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] outside the app, and says so when that fails.
Future<void> openSite(BuildContext context, Uri url, String name) async {
  var isOpen = false;
  try {
    isOpen = await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (error) {
    debugPrint('Could not open $url: $error');
  }
  if (!isOpen && context.mounted) {
    showMessage(context, 'Could not open $name.');
  }
}

typedef Site = ({String name, String logo, String url, bool isLogoWhite});

/// Places outside the app, next to each other.
class SiteRow extends StatelessWidget {
  const SiteRow({super.key, required this.sites});

  final List<Site> sites;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gaps.s,
      children: [
        for (final site in sites)
          Expanded(
            child: AppCard(
              onTap: () => openSite(context, Uri.parse(site.url), site.name),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: site.isLogoWhite ? Colors.black : null,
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
