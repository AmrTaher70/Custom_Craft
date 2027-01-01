import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:flutter/material.dart';

/// How far away something is, in words.
String distanceLabel(double kilometres) => kilometres < 1
    ? 'less than 1 km'
    : kilometres < 10
        ? '${kilometres.toStringAsFixed(1)} km'
        : '${kilometres.round()} km';

/// Where a shop is, as exactly as that is known.
String placeLabel(NearbyShop near) {
  final shop = near.shop;
  if (shop.isRough || near.kilometres.isInfinite) {
    return shop.area ?? shop.address ?? 'Place not exact';
  }
  return '${distanceLabel(near.kilometres)} away';
}

String methodsLabel(Iterable<PrintMethod> methods) =>
    methods.map((method) => method.label).join(', ');

/// "1 piece" or "30 pieces".
String piecesLabel(int count) => count == 1 ? '1 piece' : '$count pieces';

/// Such as "Read on its website on Jan 1, 2027".
String sourceLabel(BuildContext context, ShopFacts facts) {
  final day = MaterialLocalizations.of(context).formatShortDate(facts.on);
  return facts.website == null
      ? 'The shop told us on $day'
      : 'Read on its website on $day';
}
