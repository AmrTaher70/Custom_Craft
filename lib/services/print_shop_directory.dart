import 'dart:convert';

import 'package:custom_craft/models/places.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:flutter/services.dart';

/// A print shop and how far away it is.
class NearbyShop {
  const NearbyShop(this.shop, this.kilometres);

  final PrintShop shop;
  final double kilometres;
}

/// Where print shops come from. Another source, such as a server, only has to
/// give the shops of a country.
abstract interface class PrintShopSource {
  /// Who collected them, for the page that shows them.
  String get credit;
  Uri get creditUrl;

  /// Null when there is no list for the country.
  Future<List<PrintShop>?> shopsIn(String countryCode);
}

/// The lists that come with the app, see tool/print_shops/print_shops.py. They
/// are searched on the device, so nobody learns where the user is.
class OvertureShops implements PrintShopSource {
  OvertureShops({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, List<PrintShop>> _known = {};

  static const _folder = 'assets/print_shops/';

  @override
  String get credit =>
      'Overture Maps Foundation, with data of Meta, Foursquare and Microsoft';

  @override
  Uri get creditUrl => Uri.parse('https://docs.overturemaps.org/attribution/');

  @override
  Future<List<PrintShop>?> shopsIn(String countryCode) async {
    if (_known[countryCode] case final shops?) return shops;
    final file = '$_folder${countryCode.toLowerCase()}.json';
    final files = await AssetManifest.loadFromAssetBundle(_bundle);
    if (!files.listAssets().contains(file)) return null;
    final list = await _read(file);
    final confirmed = await _read('${_folder}confirmed.json');
    return _known[countryCode] = [
      for (final shop in (list['shops'] as List).cast<Map<String, dynamic>>())
        PrintShop.fromJson(
          shop,
          confirmed: confirmed[shop['id']] as Map<String, dynamic>?,
        ),
    ];
  }

  Future<Map<String, dynamic>> _read(String file) async =>
      jsonDecode(await _bundle.loadString(file, cache: false))
          as Map<String, dynamic>;
}

/// The [shops] within [radius] kilometres of a place, the closest first. Those
/// whose place is not really known come last.
List<NearbyShop> shopsNear(
  List<PrintShop> shops,
  double latitude,
  double longitude, {
  double radius = double.infinity,
}) =>
    [
      for (final shop in shops)
        if (kilometresBetween(
          latitude,
          longitude,
          shop.latitude,
          shop.longitude,
        )
            case final distance when distance <= radius)
          NearbyShop(shop, distance),
    ]..sort(
        (a, b) => a.shop.isRough == b.shop.isRough
            ? a.kilometres.compareTo(b.kilometres)
            : a.shop.isRough
                ? 1
                : -1,
      );
