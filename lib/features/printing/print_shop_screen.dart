import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/printing/print_files_screen.dart';
import 'package:custom_craft/features/printing/print_shops_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/site_row.dart';
import 'package:flutter/material.dart';

/// What is known about one print shop, what is not, and how to reach it.
class PrintShopScreen extends StatelessWidget {
  const PrintShopScreen({
    super.key,
    required this.near,
    required this.from,
    required this.design,
  });

  final NearbyShop near;

  /// Where the distance is measured from, in words.
  final String from;
  final DesignSubject design;

  @override
  Widget build(BuildContext context) {
    final shop = near.shop;
    final facts = shop.confirmed;
    final search = [shop.name, shop.address].nonNulls.join(', ');
    final place = shop.isRough ? search : '${shop.latitude},${shop.longitude}';
    final methods = shop.methods.map((method) => method.label).join(', ');
    void open(Uri url, String name) => openSite(context, url, name);
    return Scaffold(
      appBar: const PageAppBar(title: 'Print shop', leading: AppBackButton()),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gaps.m, Gaps.s, Gaps.m, Gaps.l),
          children: [
            Text(shop.name, style: AppTextStyles.headline),
            const SizedBox(height: Gaps.s),
            if (shop.address case final address?)
              SelectableText(
                address,
                textDirection: TextFonts.directionOf(address),
                textAlign: TextAlign.left,
                style: AppTextStyles.small,
              ),
            Text(
              shop.isRough
                  ? 'The map does not know the exact place. Ask the shop for '
                      'the way.'
                  : '${near.kilometres < 1 ? 'Less' : 'About'} '
                      '${distanceLabel(near.kilometres).replaceFirst('less ', '')} '
                      'from $from, in a '
                      'straight line',
              style: AppTextStyles.small,
            ),
            const SizedBox(height: Gaps.m),
            for (final phone in shop.phones)
              _Action(
                icon: Icons.call_outlined,
                label: 'Call $phone',
                onTap: () =>
                    open(Uri(scheme: 'tel', path: phone), 'the phone app'),
              ),
            if (facts?.whatsApp case final number?)
              _Action(
                icon: Icons.chat_outlined,
                label: 'WhatsApp $number',
                onTap: () => open(
                  Uri.https('wa.me', number.replaceAll(RegExp(r'\D'), '')),
                  'WhatsApp',
                ),
              ),
            _Action(
              icon: Icons.directions_outlined,
              label: 'Get directions',
              onTap: () => open(
                Uri.https(
                  'www.google.com',
                  '/maps/dir/',
                  {'api': '1', 'destination': place},
                ),
                'Google Maps',
              ),
            ),
            if (shop.website case final website?)
              _Action(
                icon: Icons.language_rounded,
                label: 'Visit website',
                onTap: () => open(website, 'the website'),
              ),
            if (shop.social case final social?)
              _Action(
                icon: Icons.groups_outlined,
                label: social.host.contains('instagram')
                    ? 'Open on Instagram'
                    : social.host.contains('facebook')
                        ? 'Open on Facebook'
                        : 'Open its page',
                onTap: () => open(social, 'the page'),
              ),
            _Action(
              icon: Icons.star_outline_rounded,
              label: 'Look for hours and reviews on Google Maps',
              onTap: () => open(
                Uri.https('www.google.com', '/maps/search/', {
                  'api': '1',
                  'query': search,
                }),
                'Google Maps',
              ),
            ),
            if (design.document != null)
              _Action(
                icon: Icons.file_present_outlined,
                label: 'Prepare my print files',
                onTap: () => openPage<void>(
                  context,
                  PrintFilesScreen(design: design, shop: shop),
                ),
              ),
            const SizedBox(height: Gaps.m),
            if (facts != null) ...[
              _title('Confirmed by the shop'),
              Text(
                'On ${MaterialLocalizations.of(context).formatShortDate(facts.on)}',
                style: AppTextStyles.small,
              ),
            ],
            if (facts == null && methods.isNotEmpty) ...[
              _title('From its name'),
              Text(
                '$methods. Ask whether that is still right.',
                style: AppTextStyles.small,
              ),
              const SizedBox(height: Gaps.m),
            ],
            for (final (name, value) in [
              if (facts != null) ('Ways of printing', methods),
              ('Opening hours', facts?.hours),
              ('Smallest order', facts?.smallestOrder),
              ('Price', facts?.price),
              ('Time it takes', facts?.turnaround),
            ])
              if (value != null && value.isNotEmpty) _Fact(name, value),
            _title('Not confirmed, ask the shop'),
            Text(
              [
                if (facts?.methods.isEmpty ?? true)
                  'Ways of printing, and whether it prints on your '
                      '${design.product?.name.toLowerCase() ?? 'product'}',
                if (facts?.price == null) 'Price',
                if (facts?.smallestOrder == null) 'Smallest order',
                if (facts?.turnaround == null) 'Time it takes',
                if (facts?.hours == null) 'Opening hours',
                if (facts?.whatsApp == null) 'WhatsApp number',
                if (facts?.requirements == null) 'What the files must be like',
              ].map((line) => '•  $line').join('\n'),
              style: AppTextStyles.small,
            ),
            const SizedBox(height: Gaps.m),
            const Text(
              'The address and contacts come from a public map and may be old. '
              'You order from the shop, not from Custom Craft.',
              style: AppTextStyles.small,
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(String text) => Semantics(
        header: true,
        child: Text(text, style: AppTextStyles.label),
      );
}

class _Fact extends StatelessWidget {
  const _Fact(this.name, this.value);

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text('$name: $value', style: AppTextStyles.small),
      );
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.s),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          backgroundColor: AppColors.card,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: Gaps.m, vertical: 10),
        ),
        child: Row(
          spacing: 12,
          children: [Icon(icon, size: 22), Expanded(child: Text(label))],
        ),
      ),
    );
  }
}
