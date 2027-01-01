import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/services/shop_search.dart';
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

/// The photo of [item], or null without one. Everything that shows it uses this,
/// so that it is loaded once.
ImageProvider? shopPhoto(ShopItem item) => item.picture == null
    ? null
    : NetworkImage(
        item.picture!,
        // Shops that do not let other pages read their pictures.
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      );

/// A product of a shop, as in a shop window. Opens its page there.
class ShopItemCard extends StatefulWidget {
  const ShopItemCard({
    super.key,
    required this.item,
    required this.countryName,
    required this.onOpen,
    this.match,
    this.photoKey,
    this.isLead = false,
    this.photoRatio,
  });

  /// How high a card of [width] is, with the user's text size.
  static double heightFor(BuildContext context, double width) =>
      width * 1.15 + 12 + MediaQuery.textScalerOf(context).scale(_textHeight);

  static const _textHeight = 162.0;

  final ShopItem item;
  final String countryName;
  final VoidCallback onOpen;

  /// Why it is there, if its photo was compared with the design.
  final ShopMatch? match;
  final Key? photoKey;

  /// Whether it is the large one.
  final bool isLead;

  /// The width of the photo against its height. The card is then as high as it
  /// needs to be. Otherwise it fills its space, see [heightFor].
  final double? photoRatio;

  @override
  State<ShopItemCard> createState() => _ShopItemCardState();
}

class _ShopItemCardState extends State<ShopItemCard> {
  bool _isHovered = false;

  ShopItem get _item => widget.item;

  @override
  Widget build(BuildContext context) {
    final price = '${_item.isFrom ? 'From ' : ''}'
        '${priceText(_item.price, _item.currency)}';
    return Semantics(
      button: true,
      child: InkWell(
        onTap: widget.onOpen,
        onHover: (isHovered) => setState(() => _isHovered = isHovered),
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.photoRatio case final ratio?)
              AspectRatio(aspectRatio: ratio, child: _photo())
            else
              Expanded(child: _photo()),
            SizedBox(
              height: widget.photoRatio != null
                  ? null
                  : MediaQuery.textScalerOf(context)
                          .scale(ShopItemCard._textHeight) +
                      12,
              child: Padding(
                padding: const EdgeInsets.only(top: 10, left: 2, right: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.small.copyWith(
                        fontSize: widget.isLead ? 17 : 15,
                        height: 1.25,
                        color: AppColors.ink,
                      ),
                    ),
                    if (widget.match case final match?)
                      _reasons([
                        if (!match.isStrong) 'Loosely related',
                        ...match.reasons,
                      ]),
                    if (_item.seller != null)
                      Text(
                        _item.seller!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.small.copyWith(fontSize: 13),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      price,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label,
                    ),
                    Text(
                      '$_stock. $_shipping',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.small.copyWith(
                        fontSize: 13,
                        color:
                            _item.isAvailable == false ? AppColors.red : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The large card has room for all of them.
  Widget _reasons(List<String> reasons) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Text(
          widget.isLead ? reasons.join('\n') : reasons.take(2).join('. '),
          maxLines: widget.isLead ? null : 2,
          overflow: widget.isLead ? null : TextOverflow.ellipsis,
          style: AppTextStyles.small.copyWith(
            fontSize: widget.isLead ? 15 : 13,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
      );

  String get _stock => switch (_item.isAvailable) {
        true => 'In stock',
        false => 'Sold out',
        null => 'Stock not known',
      };

  String get _shipping {
    if (_item.shipsTo == null) return 'Shipping not verified';
    final price = _item.shippingPrice;
    final cost = price == null
        ? ''
        : price == 0
            ? ' for free'
            : ' for ${priceText(price, _item.shippingCurrency!)}';
    return 'Delivers to ${widget.countryName}$cost';
  }

  Widget _photo() {
    return Container(
      key: widget.photoKey,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedScale(
            scale: _isHovered ? 1.04 : 1,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            child: ShopPhoto(item: _item),
          ),
          const Positioned(
            right: 10,
            bottom: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(7),
                child: Icon(
                  Icons.arrow_outward_rounded,
                  size: 17,
                  color: AppColors.ink,
                  semanticLabel: 'View product in the shop',
                ),
              ),
            ),
          ),
          if (_item.isSponsored)
            Positioned(
              left: 10,
              top: 10,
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
      ),
    );
  }
}

class ShopPhoto extends StatelessWidget {
  const ShopPhoto({super.key, required this.item});

  final ShopItem item;

  @override
  Widget build(BuildContext context) {
    const missing = ColoredBox(
      color: AppColors.stage,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.mutedText,
        ),
      ),
    );
    final photo = shopPhoto(item);
    if (photo == null) return missing;
    return Image(
      image: photo,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => missing,
    );
  }
}
