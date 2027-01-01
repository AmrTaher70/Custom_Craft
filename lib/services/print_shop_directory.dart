import 'dart:convert';

import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/models/places.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// A print shop and how far away it is.
class NearbyShop {
  const NearbyShop(this.shop, this.kilometres);

  final PrintShop shop;
  final double kilometres;
}

/// One place that print shops come from: a file, a map, a server.
abstract interface class PrintShopSource {
  /// Who collected them, for the page that shows them.
  String get credit;

  /// Null when there is nothing to open.
  Uri? get creditUrl;

  /// Empty when it knows nothing about the country.
  Future<List<PrintShop>> shopsIn(String countryCode);
}

/// What all sources know about a country.
class FoundShops {
  const FoundShops(this.shops, this.sources);

  final List<PrintShop> shops;

  /// Those that contributed.
  final List<PrintShopSource> sources;
}

/// Puts several sources together. A new one is added to the list in [standard],
/// and nothing else in the app has to change.
class PrintShopDirectory {
  PrintShopDirectory(this.sources);

  PrintShopDirectory.standard()
      : this([
          if (ServerShops.isSetUp) ServerShops(),
          WebsiteShops(),
          OvertureShops(),
        ]);

  /// The most trusted first: when two know the same shop, its entry stays.
  final List<PrintShopSource> sources;

  /// Throws only when no source answers.
  Future<FoundShops> shopsIn(String countryCode) async {
    final answers = await Future.wait([
      for (final source in sources)
        source.shopsIn(countryCode).then<List<PrintShop>?>((shops) => shops,
            onError: (Object error) {
          debugPrint('Could not load from ${source.credit}: $error');
          return null;
        }),
    ]);
    if (answers.every((shops) => shops == null)) {
      throw StateError('No list of print shops could be loaded');
    }
    final known = <String>{};
    final found = <PrintShop>[];
    for (final shops in answers.nonNulls) {
      // Branches of one shop share a phone, so only compare with other sources.
      final added = [
        for (final shop in shops)
          if (!_marksOf(shop).any(known.contains)) shop,
      ];
      found.addAll(added);
      known.addAll(added.expand(_marksOf));
    }
    return FoundShops(found, [
      for (final (i, shops) in answers.indexed)
        if (shops?.isNotEmpty ?? false) sources[i],
    ]);
  }

  /// What only one shop has.
  static Set<String> _marksOf(PrintShop shop) => {
        shop.id,
        ...shop.phones,
        if (shop.website?.host.replaceFirst('www.', '') case final host?
            when !_shared.any(host.endsWith))
          host,
      };

  /// Sites where many shops have a page.
  static const _shared = [
    'facebook.com',
    'instagram.com',
    'google.com',
    'goo.gl',
    'linktr.ee',
    'wa.me',
    'business.site',
  ];
}

/// A list that comes with the app.
Future<Map<String, dynamic>> _own(AssetBundle bundle, String file) async =>
    jsonDecode(
            await bundle.loadString('assets/print_shops/$file', cache: false))
        as Map<String, dynamic>;

/// Shops whose own websites were read, with the page and the day. See
/// SHOPPING_AND_PRINTING.md for how they are chosen.
class WebsiteShops implements PrintShopSource {
  WebsiteShops({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  late final _all = _own(_bundle, 'websites.json');

  @override
  String get credit => 'The shops’ own websites';

  @override
  Uri? get creditUrl => null;

  @override
  Future<List<PrintShop>> shopsIn(String countryCode) async => [
        for (final shop in (await _all)[countryCode] as List? ?? const [])
          PrintShop.fromJson(shop as Map<String, dynamic>),
      ];
}

/// Businesses on a public map, see tool/print_shops/print_shops.py. They are
/// searched on the device, so nobody learns where the user is.
class OvertureShops implements PrintShopSource {
  OvertureShops({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, List<PrintShop>> _known = {};

  @override
  String get credit =>
      'Overture Maps Foundation, with data of Meta, Foursquare and Microsoft';

  @override
  Uri get creditUrl => Uri.parse('https://docs.overturemaps.org/attribution/');

  @override
  Future<List<PrintShop>> shopsIn(String countryCode) async {
    if (_known[countryCode] case final shops?) return shops;
    final file = '${countryCode.toLowerCase()}.json';
    final files = await AssetManifest.loadFromAssetBundle(_bundle);
    if (!files.listAssets().contains('assets/print_shops/$file')) return [];
    final list = await _own(_bundle, file);
    final confirmed = await _own(_bundle, 'confirmed.json');
    return _known[countryCode] = [
      for (final shop in (list['shops'] as List).cast<Map<String, dynamic>>())
        PrintShop.fromJson(
          shop,
          confirmed: confirmed[shop['id']] as Map<String, dynamic>?,
        ),
    ];
  }
}

/// A list on a server, in the form of websites.json. With it, shops change
/// without a new version of the app. Off until PRINT_SHOPS_URL is set.
class ServerShops implements PrintShopSource {
  ServerShops({String url = AppConfig.printShopsUrl, http.Client? client})
      : _url = Uri.parse(url),
        _client = client ?? http.Client();

  static bool get isSetUp => AppConfig.printShopsUrl.startsWith('https://');

  final Uri _url;
  final http.Client _client;
  Map<String, dynamic>? _all;

  @override
  String get credit => 'Custom Craft';

  @override
  Uri? get creditUrl => null;

  @override
  Future<List<PrintShop>> shopsIn(String countryCode) async {
    if (_all == null) {
      final answer =
          await _client.get(_url).timeout(const Duration(seconds: 6));
      if (answer.statusCode != 200) {
        throw StateError('Status ${answer.statusCode}');
      }
      _all = jsonDecode(utf8.decode(answer.bodyBytes)) as Map<String, dynamic>;
    }
    return [
      for (final shop in _all![countryCode] as List? ?? const [])
        PrintShop.fromJson(shop as Map<String, dynamic>),
    ];
  }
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

/// How many shops of the map are close enough to be listed first.
const nearbyRadius = 25.0;

/// The shops that say they print [kind], or anything when it is null, and reach somebody at a place: they
/// deliver to the country or are not further than [reach] kilometres away. The
/// best first: those that offer [method], take [pieces], and say the most.
List<NearbyShop> shopsFor(
  List<PrintShop> shops, {
  required String? kind,
  required String countryCode,
  double? latitude,
  double? longitude,
  PrintMethod? method,
  int pieces = 1,
  double reach = 60,
}) {
  final found = [
    for (final shop in shops)
      if (kind == null ? shop.facts != null : shop.prints(kind))
        NearbyShop(
          shop,
          latitude == null || longitude == null
              ? double.infinity
              : kilometresBetween(
                  latitude,
                  longitude,
                  shop.latitude,
                  shop.longitude,
                ),
        ),
  ].where(
    (near) =>
        near.kilometres <= reach ||
        near.shop.facts!.deliversTo.contains(countryCode),
  );
  int score(NearbyShop near) {
    final facts = near.shop.facts!;
    return (method != null && facts.methods.contains(method) ? 100 : 0) +
        (facts.minPieces == null ? 10 : (facts.minPieces! <= pieces ? 20 : 0)) +
        (near.kilometres <= reach ? 4 : 0) +
        (facts.prices.containsKey(kind) ? 2 : 0) +
        (facts.whatsApp != null ? 1 : 0);
  }

  return found.toList()
    ..sort((a, b) {
      final better = score(b).compareTo(score(a));
      return better != 0 ? better : a.kilometres.compareTo(b.kilometres);
    });
}
