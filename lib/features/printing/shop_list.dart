import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/journey/thread_painter.dart';
import 'package:custom_craft/features/printing/shop_words.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/widgets/site_row.dart';
import 'package:flutter/material.dart';

/// A way to reach a shop that leaves the app.
typedef ShopContact = ({IconData icon, String label, Uri url, String app});

ShopContact? whatsAppOf(PrintShop shop) => switch (shop.facts?.whatsApp) {
      final number? => (
          icon: Icons.chat_outlined,
          label: 'WhatsApp',
          url: Uri.https('wa.me', number.replaceAll(RegExp(r'\D'), '')),
          app: 'WhatsApp',
        ),
      _ => null,
    };

ShopContact? callOf(PrintShop shop) => shop.phones.isEmpty
    ? null
    : (
        icon: Icons.call_outlined,
        label: 'Call',
        url: Uri(scheme: 'tel', path: shop.phones.first),
        app: 'the phone app',
      );

/// Null for shops that nobody can walk into.
ShopContact? directionsTo(PrintShop shop) {
  if (shop.isOnline) return null;
  final words = [shop.name, shop.address ?? shop.area].nonNulls.join(', ');
  return (
    icon: Icons.directions_outlined,
    label: 'Directions',
    url: Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination':
          shop.isRough ? words : '${shop.latitude},${shop.longitude}',
    }),
    app: 'Google Maps',
  );
}

ShopContact? websiteOf(PrintShop shop) => switch (shop.website) {
      final url? => (
          icon: Icons.language_rounded,
          label: 'Website',
          url: url,
          app: 'the website',
        ),
      _ => null,
    };

/// The shop that fits best, with the quickest ways to reach it.
class LeadShop extends StatelessWidget {
  const LeadShop({
    super.key,
    required this.near,
    required this.kind,
    required this.method,
    required this.onOpen,
  });

  final NearbyShop near;
  final String? kind;
  final PrintMethod? method;
  final VoidCallback onOpen;

  static const _soft = Color(0xffC5DEDF);

  @override
  Widget build(BuildContext context) {
    final shop = near.shop;
    final facts = shop.facts!;
    final contacts = [whatsAppOf(shop) ?? callOf(shop), websiteOf(shop)];
    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Gaps.s,
                children: [
                  Expanded(
                    child: Text(
                      shop.name,
                      style: AppTextStyles.headline
                          .copyWith(fontSize: 27, color: Colors.white),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child:
                        Icon(Icons.arrow_forward_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                placeLabel(near),
                style: AppTextStyles.small.copyWith(color: _soft),
              ),
              const SizedBox(height: Gaps.m),
              Text(
                _offer(facts, kind, method),
                style: AppTextStyles.small
                    .copyWith(fontSize: 16, color: Colors.white),
              ),
              const SizedBox(height: Gaps.s),
              Text(
                sourceLabel(context, facts),
                style: AppTextStyles.small.copyWith(color: _soft),
              ),
              const SizedBox(height: Gaps.s),
              Wrap(
                spacing: Gaps.s,
                children: [
                  for (final contact in contacts.nonNulls)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.mint,
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.only(right: Gaps.m),
                      ),
                      onPressed: () =>
                          openSite(context, contact.url, contact.app),
                      icon: Icon(contact.icon, size: 20),
                      label: Text(contact.label),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a shop says about the chosen product and way of printing, in a few
/// words, and what it leaves open.
String _offer(ShopFacts facts, String? kind, PrintMethod? method) => [
      if (facts.prices[kind] case final price?) price,
      if (method != null && !facts.methods.contains(method))
        facts.methods.isEmpty
            ? 'Does not say how it prints'
            : 'Offers ${methodsLabel(facts.methods)}, not ${method.label}'
      else if (facts.methods.isNotEmpty)
        methodsLabel(facts.methods),
      if (facts.minPieces case final least?) 'From ${piecesLabel(least)}',
    ].join('. ');

/// One more shop, as a line of a list and not as a card.
class ShopRow extends StatelessWidget {
  const ShopRow({
    super.key,
    required this.near,
    required this.onOpen,
    this.kind,
    this.method,
  });

  final NearbyShop near;
  final VoidCallback onOpen;
  final String? kind;
  final PrintMethod? method;

  @override
  Widget build(BuildContext context) {
    final shop = near.shop;
    final facts = shop.facts;
    final address = facts == null ? shop.address : null;
    final more = facts != null
        ? _offer(facts, kind, method)
        : shop.methods.isEmpty
            ? ''
            : 'Its name mentions ${methodsLabel(shop.methods)}';
    return InkWell(
      onTap: onOpen,
      child: CustomPaint(
        painter: const SeamLine(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gaps.m),
          child: Row(
            spacing: Gaps.m,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 3,
                  children: [
                    Text(
                      shop.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label.copyWith(fontSize: 18),
                    ),
                    Text(placeLabel(near), style: AppTextStyles.small),
                    if (address != null)
                      Text(
                        address,
                        textDirection: TextFonts.directionOf(address),
                        textAlign: TextAlign.left,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.small,
                      ),
                    if (more.isNotEmpty)
                      Text(
                        more,
                        style:
                            AppTextStyles.small.copyWith(color: AppColors.icon),
                      ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.mutedText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A seam above a line of a list.
class SeamLine extends CustomPainter {
  const SeamLine();

  @override
  void paint(Canvas canvas, Size size) => paintSeam(
        canvas,
        Path()
          ..moveTo(0, 0)
          ..lineTo(size.width, 0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xffC6D5D7),
        stitch: 6,
        gap: 6,
      );

  @override
  bool shouldRepaint(SeamLine old) => false;
}

/// Where the shops of a page come from.
class ShopSources extends StatelessWidget {
  const ShopSources({super.key, required this.sources});

  final List<PrintShopSource> sources;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Gaps.m),
        child: Column(
          children: [
            const Text(
              'You order from the shops, not from Custom Craft. None of them '
              'pays to be here. Ask for a sample before a large order.',
              textAlign: TextAlign.center,
              style: AppTextStyles.small,
            ),
            for (final source in sources)
              if (source.creditUrl case final url?)
                TextButton(
                  onPressed: () => openSite(context, url, 'the page'),
                  child: Text(
                    'Map data: ${source.credit}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
          ],
        ),
      );
}
