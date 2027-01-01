import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:custom_craft/core/config.dart';
import 'package:http/http.dart' as http;

/// A product in a real shop, as the shop describes it.
class ShopItem {
  const ShopItem({
    required this.source,
    required this.id,
    required this.title,
    required this.url,
    required this.price,
    required this.currency,
    this.description = '',
    this.picture,
    this.seller,
    this.isFrom = false,
    this.isAvailable,
    this.shipsTo,
    this.shippingPrice,
    this.shippingCurrency,
    this.isSponsored = false,
  });

  factory ShopItem.fromJson(Map<String, dynamic> json) => ShopItem(
        source: json['source'] as String,
        id: json['id'] as String,
        title: json['title'] as String,
        url: Uri.parse(json['url'] as String),
        price: (json['price'] as num).toDouble(),
        currency: json['currency'] as String,
        description: json['description'] as String? ?? '',
        picture: json['picture'] as String?,
        seller: json['seller'] as String?,
        isFrom: json['isFrom'] as bool? ?? false,
        isAvailable: json['isAvailable'] as bool?,
        shipsTo: json['shipsTo'] as String?,
        shippingPrice:
            ((json['shipping'] as Map?)?['price'] as num?)?.toDouble(),
        shippingCurrency: (json['shipping'] as Map?)?['currency'] as String?,
        isSponsored: json['isSponsored'] as bool? ?? false,
      );

  /// The id of the [ShopSource] that found it.
  final String source;
  final String id;
  final String title;
  final String description;
  final String? picture;
  final String? seller;

  /// The shop's own page, exactly as it was given.
  final Uri url;
  final double price;
  final String currency;

  /// Whether other sizes or colours cost more.
  final bool isFrom;

  /// Null when the shop does not say.
  final bool? isAvailable;

  /// The country that the shop confirmed to send it to. Null when nobody
  /// confirmed anything.
  final String? shipsTo;

  /// The cheapest way there, if the shop says what it costs.
  final double? shippingPrice;
  final String? shippingCurrency;

  /// Whether somebody paid for its place in the list.
  final bool isSponsored;
}

/// A design, as the search gets to see it. The print is kept apart from the
/// product, so that nobody takes the color of the cloth for that of the print.
class ShopDesign {
  const ShopDesign({
    required this.whole,
    required this.product,
    required this.cloth,
    this.artwork,
    this.colors = const [],
  });

  /// The product with its print.
  final Uint8List whole;

  /// The print alone. Null when only a picture of the product is left.
  final Uint8List? artwork;

  /// What shops call the product and its color. Empty when it is not known.
  final String product;
  final String cloth;

  /// The measured colors of the print, as "hex" and "share".
  final List<Map<String, dynamic>> colors;

  Map<String, dynamic> toJson() => {
        'whole': base64Encode(whole),
        if (artwork != null) 'artwork': base64Encode(artwork!),
        'product': product,
        'cloth': cloth,
      };
}

/// What the AI sees in the print of a design.
class ShopLook {
  const ShopLook(this.json);

  /// As the server gave it, and wants it back.
  final Map<String, dynamic> json;

  String _text(String key) => json[key] as String? ?? '';

  String get subject => _text('subject');
  String get style => _text('style');
  String get colors => _text('colors');

  /// What is looked for first.
  String get search =>
      (json['searches'] as List?)?.firstOrNull as String? ??
      [colors, subject].where((words) => words.isNotEmpty).join(' ');
}

/// Why a product is shown.
class ShopMatch {
  const ShopMatch({
    required this.fit,
    required this.isStrong,
    required this.colors,
    required this.reasons,
  });

  factory ShopMatch.fromJson(Map<String, dynamic> json) => ShopMatch(
        fit: (json['fit'] as num).toDouble(),
        isStrong: json['isStrong'] as bool,
        colors: (json['colors'] as num).toDouble(),
        reasons: (json['reasons'] as List).cast<String>(),
      );

  /// Only good for sorting. It is no percentage.
  final double fit;

  /// Otherwise it has only something in common with the design.
  final bool isStrong;

  /// How alike the AI finds the colors, from 0 to 3. It is often too kind.
  final double colors;

  /// Written for the user.
  final List<String> reasons;
}

/// Where products were searched.
class ShopSource {
  const ShopSource({
    required this.id,
    required this.name,
    this.hasFailed = false,
  });

  factory ShopSource.fromJson(Map<String, dynamic> json) => ShopSource(
        id: json['id'] as String,
        name: json['name'] as String,
        hasFailed: json['hasFailed'] as bool,
      );

  final String id;
  final String name;
  final bool hasFailed;
}

class ShopPage {
  const ShopPage({
    required this.items,
    required this.sources,
    required this.checkedAt,
    this.next,
  });

  factory ShopPage.fromJson(Map<String, dynamic> json) => ShopPage(
        items: [
          for (final item in json['items'] as List)
            ShopItem.fromJson(item as Map<String, dynamic>),
        ],
        sources: [
          for (final source in json['sources'] as List)
            ShopSource.fromJson(source as Map<String, dynamic>),
        ],
        checkedAt: DateTime.parse(json['checkedAt'] as String),
        next: json['next'] as String?,
      );

  /// The best match comes first.
  final List<ShopItem> items;
  final List<ShopSource> sources;

  /// When the shops gave these prices.
  final DateTime checkedAt;

  /// Asks for more. Null when this was all.
  final String? next;
}

/// What is looked for.
class ShopWish {
  const ShopWish({
    required this.words,
    required this.countryCode,
    required this.currency,
    this.titles = const [],
    this.picture,
    this.color,
    this.gender,
    this.minPrice,
    this.maxPrice,
    this.shipsHere = true,
    this.isLocal = false,
    this.inStock = true,
    this.look,
    this.design,
  });

  /// Empty to look for what [look] says.
  final String words;
  final String countryCode;
  final String currency;

  /// See [ShopWords.titles]. Empty finds every kind of product.
  final List<String> titles;

  /// Finds what looks like this as well.
  final Uint8List? picture;
  final String? color;
  final String? gender;
  final double? minPrice;
  final double? maxPrice;

  /// Only what is confirmed to be sent to the country.
  final bool shipsHere;

  /// Only shops in the country.
  final bool isLocal;
  final bool inStock;

  /// Both are needed to search for what looks like a design.
  final ShopLook? look;
  final ShopDesign? design;

  Map<String, dynamic> toJson() => {
        if (words.isNotEmpty) 'words': words,
        if (look != null) 'look': look!.json,
        if (design != null) ...{
          'product': design!.product,
          'cloth': design!.cloth,
        },
        'country': countryCode,
        'currency': currency,
        'kind': titles,
        if (picture != null) 'picture': base64Encode(picture!),
        if (color != null) 'color': color,
        if (gender != null) 'gender': gender,
        if (minPrice != null) 'minPrice': minPrice,
        if (maxPrice != null) 'maxPrice': maxPrice,
        'shipsHere': shipsHere,
        'isLocal': isLocal,
        'inStock': inStock,
      };
}

class ShopException implements Exception {
  const ShopException(this.message);

  /// Written for the user.
  final String message;
}

/// Finds products of real shops through our server in `ai_server/`, which
/// knows the shops and keeps their keys.
class ShopSearch {
  ShopSearch({http.Client? client, this.baseUrl = AppConfig.aiUrl})
      : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  bool get isSetUp => baseUrl.isNotEmpty;

  /// What is printed on [design].
  Future<ShopLook> describe(ShopDesign design) async => ShopLook(
        await _post(
          '/shop/look',
          utf8.encode(
            jsonEncode({...design.toJson(), 'colors': design.colors}),
          ),
          'application/json',
        ),
      );

  /// How many photos are compared at once. The server takes no more.
  static const mostCompared = 42;

  /// A small photo of [item], or null if it cannot be read.
  Future<Uint8List?> photoOf(ShopItem item) async {
    var address = Uri.parse(item.picture!);
    if (address.host == 'cdn.shopify.com') {
      address = address.replace(
        queryParameters: {...address.queryParameters, 'width': '256'},
      );
    }
    try {
      final answer =
          await _client.get(address).timeout(const Duration(seconds: 8));
      return answer.statusCode == 200 ? answer.bodyBytes : null;
    } catch (_) {
      return null;
    }
  }

  /// Looks at the photos of [items] and gives those that resemble [design], by
  /// their id. The others have nothing to do with it.
  Future<Map<String, ShopMatch>> compare(
    ShopDesign design,
    ShopLook look,
    Iterable<ShopItem> items,
  ) async {
    final answer = await _post(
      '/shop/compare',
      utf8.encode(
        jsonEncode({
          ...design.toJson(),
          'look': look.json,
          'products': [
            for (final item in items.take(mostCompared))
              {'id': item.id, 'picture': item.picture},
          ],
        }),
      ),
      'application/json',
    );
    try {
      return {
        for (final match in answer['matches'] as List)
          match['id'] as String:
              ShopMatch.fromJson(match as Map<String, dynamic>),
      };
    } catch (_) {
      throw const ShopException(_failed);
    }
  }

  Future<ShopPage> search(ShopWish wish, {String? next}) async {
    final answer = await _post(
      '/shop/search',
      utf8.encode(
        jsonEncode({...wish.toJson(), if (next != null) 'next': next}),
      ),
      'application/json',
    );
    try {
      return ShopPage.fromJson(answer);
    } catch (_) {
      throw const ShopException(_failed);
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    List<int> body,
    String type,
  ) async {
    Future<http.Response> send() => _client
        .post(
          Uri.parse('$baseUrl$path'),
          headers: {'Content-Type': type},
          body: body,
        )
        .timeout(const Duration(seconds: 40));
    http.Response response;
    try {
      try {
        response = await send();
      } on http.ClientException {
        // Phones reuse a connection that the server may just have closed.
        response = await send();
      }
    } on http.ClientException {
      throw const ShopException(
        'Could not reach the shops. Check your connection.',
      );
    } on TimeoutException {
      throw const ShopException('This took too long. Please try again.');
    }
    Object? answer;
    try {
      answer = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      // Not from our server.
    }
    if (answer is! Map<String, dynamic>) throw const ShopException(_failed);
    if (response.statusCode == 200) return answer;
    throw ShopException(_messages[answer['code']] ?? _failed);
  }

  static const _failed =
      'The shops did not answer properly. Please try again later.';

  static const _messages = {
    'your_limit':
        'You have used all your searches for today. There are new ones '
            'tomorrow.',
    'our_limit':
        'All searches for today are used up. There are new ones tomorrow.',
    'shops_busy': 'The shops are busy. Please try again in a minute.',
    'no_shops': 'No shop can be searched at the moment.',
    'ai_failed':
        'Your design could not be compared with the products. Please try again.',
    // The app is newer than the server.
    'not_found': 'The search is not available yet.',
  };
}
