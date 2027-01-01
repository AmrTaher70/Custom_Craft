import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/printing/print_files_screen.dart';
import 'package:custom_craft/features/printing/shop_list.dart';
import 'package:custom_craft/features/printing/shop_words.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/site_row.dart';
import 'package:flutter/material.dart';

/// What is known about one print shop, who says so, and how to reach it.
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
    final facts = shop.facts;
    final kind = design.product == null ? null : printKind(design.product!.id);
    final what = design.product?.name.toLowerCase() ?? 'product';
    final contacts = [
      whatsAppOf(shop),
      callOf(shop),
      directionsTo(shop),
      websiteOf(shop),
    ].nonNulls.toList();
    final known = [
      if (facts != null) ...[
        ('Ways of printing', methodsLabel(facts.methods)),
        ('Price for your $what', facts.prices[kind] ?? ''),
        (
          'Smallest order',
          facts.minPieces == null ? '' : piecesLabel(facts.minPieces!),
        ),
        ('Time it takes', facts.turnaround ?? ''),
        ('Delivery', facts.delivery ?? ''),
        ('Open', facts.hours ?? ''),
      ],
    ].where((fact) => fact.$2.isNotEmpty);
    final unknown = [
      if (kind == null || !shop.prints(kind)) 'whether it prints on your $what',
      if (facts?.methods.isEmpty ?? true) 'how it prints',
      if (facts?.prices[kind] == null) 'the price',
      if (facts?.minPieces == null) 'the smallest order',
      if (facts?.turnaround == null) 'how long it takes',
      if (facts?.requirements == null) 'what the files must be like',
    ];
    final words = [shop.name, shop.address ?? shop.area].nonNulls.join(', ');
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, Gaps.l),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: AppBackButton(),
                  ),
                  const SizedBox(height: Gaps.s),
                  Semantics(
                    header: true,
                    child: Text(
                      shop.name,
                      style: AppTextStyles.headline.copyWith(fontSize: 36),
                    ),
                  ),
                  const SizedBox(height: Gaps.s),
                  Text(
                    shop.isOnline
                        ? shop.area ?? 'Works online'
                        : shop.isRough || near.kilometres.isInfinite
                            ? shop.area ?? 'The exact place is not known'
                            : 'About ${distanceLabel(near.kilometres)} from '
                                '$from, in a straight line',
                    style: AppTextStyles.small.copyWith(fontSize: 16),
                  ),
                  if (shop.address case final address?)
                    SelectableText(
                      address,
                      textDirection: TextFonts.directionOf(address),
                      textAlign: TextAlign.left,
                      style: AppTextStyles.small,
                    ),
                  const SizedBox(height: Gaps.l),
                  Wrap(
                    spacing: Gaps.s,
                    runSpacing: Gaps.s,
                    children: [
                      for (final (i, contact) in contacts.indexed)
                        _Contact(contact: contact, isFirst: i == 0),
                    ],
                  ),
                  if (facts?.note case final note?) ...[
                    const SizedBox(height: Gaps.l),
                    Text(
                      note,
                      style: AppTextStyles.small
                          .copyWith(fontSize: 17, color: AppColors.icon),
                    ),
                  ],
                  const SizedBox(height: Gaps.l),
                  for (final (name, value) in known) _Fact(name, value),
                  if (facts == null && shop.methods.isNotEmpty)
                    _Fact(
                      'Ways of printing',
                      'Its name mentions ${methodsLabel(shop.methods)}',
                    ),
                  if (unknown.isNotEmpty)
                    _Fact('Ask the shop', '${_list(unknown)}.'),
                  const SizedBox(height: Gaps.m),
                  Text(
                    facts == null
                        ? 'This shop comes from a public map. Nobody has '
                            'checked what it offers, and its contacts may be '
                            'old.'
                        : '${sourceLabel(context, facts)}. It can have changed '
                            'since.',
                    style: AppTextStyles.small,
                  ),
                  const SizedBox(height: Gaps.s),
                  Wrap(
                    children: [
                      if (facts?.website case final page?)
                        _link(context, 'See the page', page, 'the website'),
                      if (shop.social case final social?)
                        _link(
                          context,
                          social.host.contains('instagram')
                              ? 'Instagram'
                              : social.host.contains('facebook')
                                  ? 'Facebook'
                                  : 'Its other page',
                          social,
                          'the page',
                        ),
                      for (final phone in shop.phones.skip(1))
                        _link(
                          context,
                          'Call $phone',
                          Uri(scheme: 'tel', path: phone),
                          'the phone app',
                        ),
                      _link(
                        context,
                        'Photos and reviews on Google Maps',
                        Uri.https('www.google.com', '/maps/search/', {
                          'api': '1',
                          'query': words,
                        }),
                        'Google Maps',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (design.document != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, Gaps.s, 20, Gaps.m),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                  ),
                  onPressed: () => openPage<void>(
                    context,
                    PrintFilesScreen(design: design, shop: shop),
                  ),
                  child: const Text('Prepare print files'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _list(List<String> parts) {
    final text = parts.length == 1
        ? parts.single
        : '${parts.take(parts.length - 1).join(', ')} and ${parts.last}';
    return text[0].toUpperCase() + text.substring(1);
  }

  static Widget _link(
    BuildContext context,
    String label,
    Uri url,
    String name,
  ) =>
      Padding(
        padding: const EdgeInsets.only(right: Gaps.m),
        child: TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
          ),
          onPressed: () => openSite(context, url, name),
          child: Text(label),
        ),
      );
}

class _Fact extends StatelessWidget {
  const _Fact(this.name, this.value);

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const SeamLine(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 2,
            children: [
              Text(name, style: AppTextStyles.small),
              Text(
                value,
                style: AppTextStyles.label
                    .copyWith(fontWeight: FontWeight.w500, height: 1.3),
              ),
            ],
          ),
        ),
      );
}

class _Contact extends StatelessWidget {
  const _Contact({required this.contact, required this.isFirst});

  final ShopContact contact;
  final bool isFirst;

  @override
  Widget build(BuildContext context) => ElevatedButton.icon(
        onPressed: () => openSite(context, contact.url, contact.app),
        style: ElevatedButton.styleFrom(
          backgroundColor: isFirst ? AppColors.ink : AppColors.tint,
          foregroundColor: isFirst ? Colors.white : AppColors.ink,
        ),
        icon: Icon(contact.icon, size: 20),
        label: Text(contact.label),
      );
}
