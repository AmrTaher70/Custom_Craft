import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';

/// Such as "EGP 1,250" or "USD 24.99".
String priceText(double price, String currency) {
  final text = price.toStringAsFixed(price % 1 == 0 ? 0 : 2);
  final [whole, ...rest] = text.split('.');
  final grouped = whole.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ',',
  );
  return [
    '$currency $grouped',
    ...rest,
  ].join('.');
}

/// A product of a shop. Opens its page there.
class ShopItemCard extends StatelessWidget {
  const ShopItemCard({
    super.key,
    required this.item,
    required this.countryName,
    required this.onOpen,
  });

  /// How high a card of [width] is, with the user's text size.
  static double heightFor(BuildContext context, double width) =>
      width + 24 + MediaQuery.textScalerOf(context).scale(182);

  final ShopItem item;
  final String countryName;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 1, child: _picture()),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.small.copyWith(color: AppColors.icon),
                  ),
                  if (item.seller != null)
                    Text(
                      item.seller!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.small.copyWith(fontSize: 13),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.isFrom ? 'From ' : ''}'
                    '${priceText(item.price, item.currency)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    switch (item.isAvailable) {
                      true => 'In stock',
                      false => 'Sold out',
                      null => 'Stock not known',
                    },
                    style: AppTextStyles.small.copyWith(
                      fontSize: 13,
                      color: item.isAvailable == false ? AppColors.red : null,
                    ),
                  ),
                  Text(
                    _shipping,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.small.copyWith(
                      fontSize: 13,
                      color: item.shipsTo != null ? AppColors.primary : null,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    spacing: 4,
                    children: [
                      Flexible(
                        child: Text(
                          'View product',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.small.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _shipping {
    if (item.shipsTo == null) return 'Shipping availability not verified';
    final price = item.shippingPrice;
    final cost = price == null
        ? ''
        : price == 0
            ? ' for free'
            : ' for ${priceText(price, item.shippingCurrency!)}';
    return 'Delivers to $countryName$cost';
  }

  Widget _picture() {
    const missing = ColoredBox(
      color: AppColors.stage,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: AppColors.mutedText,
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (item.picture case final picture?)
          ColoredBox(
            color: Colors.white,
            child: Image.network(
              picture,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              // Shops that do not let other pages read their pictures.
              webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
              errorBuilder: (_, __, ___) => missing,
            ),
          )
        else
          missing,
        if (item.isSponsored)
          Positioned(
            left: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Sponsored',
                style: AppTextStyles.small.copyWith(
                  fontSize: 12,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
