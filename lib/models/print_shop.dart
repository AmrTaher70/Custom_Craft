import 'package:flutter/foundation.dart';

/// A way to bring a picture onto a product.
enum PrintMethod {
  dtf('DTF', 'Printed on film and pressed on'),
  dtg('DTG', 'Printed straight onto the cloth'),
  screen('Screen printing', 'One screen for each color'),
  sublimation('Sublimation', 'Dyes light polyester'),
  embroidery('Embroidery', 'Sewn with thread'),
  vinyl('Vinyl', 'Cut from colored film'),
  heat('Heat transfer', 'Pressed on from paper or film'),
  uv('UV printing', 'Ink hardened with light');

  const PrintMethod(this.label, this.note);

  final String label;
  final String note;

  static PrintMethod? byName(Object? name) =>
      values.where((method) => method.name == name).firstOrNull;
}

/// The kind of thing that a product is, as print shops list it.
String printKind(String productId) => switch (productId) {
      'tshirt' || 'tshirt_women' => 'tshirt',
      'long_sleeve_woman' => 'long_sleeve',
      'baby_tshirt' || 'baby_bodysuit' => 'baby',
      'cover' => 'phone_cover',
      _ => productId,
    };

/// What a print shop needs from a file, as the shop itself has said. Without
/// it, files are made for general use.
@immutable
class PrintRequirements {
  const PrintRequirements({
    this.minDpi,
    this.maxWidth,
    this.maxHeight,
    this.fileType,
    this.colorProfile,
    this.bleed,
    this.notes,
  });

  factory PrintRequirements.fromJson(Map<String, dynamic> json) =>
      PrintRequirements(
        minDpi: json['minDpi'] as int?,
        maxWidth: (json['maxWidthCm'] as num?)?.toDouble(),
        maxHeight: (json['maxHeightCm'] as num?)?.toDouble(),
        fileType: json['fileType'] as String?,
        colorProfile: json['colorProfile'] as String?,
        bleed: (json['bleedMm'] as num?)?.toDouble(),
        notes: json['notes'] as String?,
      );

  final int? minDpi;

  /// Centimetres of the largest print.
  final double? maxWidth;
  final double? maxHeight;

  /// Such as "PNG".
  final String? fileType;
  final String? colorProfile;

  /// Millimetres around the picture.
  final double? bleed;
  final String? notes;
}

/// What a shop says about itself, and where it said so. Everything else can be
/// missing, and what is missing is not known.
@immutable
class ShopFacts {
  const ShopFacts({
    required this.on,
    this.website,
    this.methods = const [],
    this.products = const {},
    this.prices = const {},
    this.minPieces,
    this.whatsApp,
    this.hours,
    this.turnaround,
    this.delivery,
    this.deliversTo = const {},
    this.note,
    this.requirements,
  });

  factory ShopFacts.fromJson(Map<String, dynamic> json) => ShopFacts(
        on: DateTime.parse(json['checkedOn'] as String),
        website: webLink(json['source']),
        methods: [
          for (final name in json['methods'] as List? ?? const [])
            if (PrintMethod.byName(name) case final method?) method,
        ],
        products: {...(json['products'] as List? ?? const []).cast<String>()},
        prices: (json['prices'] as Map? ?? const {}).cast(),
        minPieces: json['minPieces'] as int?,
        whatsApp: json['whatsApp'] as String?,
        hours: json['hours'] as String?,
        turnaround: json['turnaround'] as String?,
        delivery: json['delivery'] as String?,
        deliversTo: {
          ...(json['deliversTo'] as List? ?? const []).cast<String>(),
        },
        note: json['note'] as String?,
        requirements: switch (json['requirements']) {
          final Map<String, dynamic> json => PrintRequirements.fromJson(json),
          _ => null,
        },
      );

  /// When it was read or said.
  final DateTime on;

  /// The page of the shop that says it. Null when the shop told us directly.
  final Uri? website;
  final List<PrintMethod> methods;

  /// See [printKind].
  final Set<String> products;

  /// In words, by the kind of product.
  final Map<String, String> prices;

  /// The smallest order.
  final int? minPieces;
  final String? whatsApp;
  final String? hours;
  final String? turnaround;
  final String? delivery;

  /// Codes of countries.
  final Set<String> deliversTo;
  final String? note;
  final PrintRequirements? requirements;
}

/// Why a shop may print on clothes.
enum ClothesHint {
  /// Its own name says so.
  name,

  /// A map lists it as a T-shirt printer, which is often wrong.
  listing,
}

Uri? webLink(Object? link) {
  final url = link is String ? Uri.tryParse(link) : null;
  return url != null && (url.isScheme('https') || url.isScheme('http'))
      ? url
      : null;
}

/// A business that prints.
@immutable
class PrintShop {
  const PrintShop({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.isRough = false,
    this.isOnline = false,
    this.area,
    this.address,
    this.phones = const [],
    this.website,
    this.social,
    this.clothes,
    this.namedMethods = const [],
    this.facts,
  });

  factory PrintShop.fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? confirmed,
  }) {
    // Shops that only work online have no place.
    final [latitude, longitude] =
        (json['at'] as List? ?? const [0, 0]).cast<num>();
    final facts = confirmed ?? json['facts'] as Map<String, dynamic>?;
    return PrintShop(
      id: json['id'] as String,
      name: json['name'] as String,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      isRough: json['rough'] as bool? ?? false,
      isOnline: json['isOnline'] as bool? ?? false,
      area: json['area'] as String?,
      address: json['address'] as String?,
      phones: (json['phones'] as List? ?? const []).cast(),
      website: webLink(json['website']),
      social: webLink(json['social']),
      clothes: ClothesHint.values
          .where((hint) => hint.name == json['clothes'])
          .firstOrNull,
      namedMethods: [
        for (final name in json['methods'] as List? ?? const [])
          if (PrintMethod.byName(name) case final method?) method,
      ],
      facts: facts == null ? null : ShopFacts.fromJson(facts),
    );
  }

  final String id;
  final String name;
  final double latitude;
  final double longitude;

  /// Whether the place is only somewhere in its city, so that a distance would
  /// be wrong.
  final bool isRough;

  /// Whether it takes orders online only, so that nobody can walk in.
  final bool isOnline;

  /// Such as "Nasr City, Cairo".
  final String? area;
  final String? address;

  /// With the code of the country, such as +20.
  final List<String> phones;
  final Uri? website;

  /// Its page on Facebook or Instagram.
  final Uri? social;
  final ClothesHint? clothes;

  /// What its name mentions. The shop has to confirm it.
  final List<PrintMethod> namedMethods;

  /// Null as long as only a map knows the shop.
  final ShopFacts? facts;

  /// Whether the shop says that it prints on [kind], see [printKind].
  bool prints(String kind) => facts?.products.contains(kind) ?? false;

  /// What the shop says it can do, or else what its name mentions.
  List<PrintMethod> get methods =>
      facts?.methods.isNotEmpty ?? false ? facts!.methods : namedMethods;
}
