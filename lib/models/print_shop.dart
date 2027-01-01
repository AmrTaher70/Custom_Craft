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
  uv('UV printing', 'For hard things such as phone covers');

  const PrintMethod(this.label, this.note);

  final String label;
  final String note;

  static PrintMethod? byName(Object? name) =>
      values.where((method) => method.name == name).firstOrNull;
}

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

/// What a shop has confirmed about itself. Everything can be missing, and what
/// is missing is not known.
@immutable
class ConfirmedFacts {
  const ConfirmedFacts({
    required this.on,
    this.methods = const [],
    this.whatsApp,
    this.hours,
    this.smallestOrder,
    this.price,
    this.turnaround,
    this.requirements,
  });

  factory ConfirmedFacts.fromJson(Map<String, dynamic> json) => ConfirmedFacts(
        on: DateTime.parse(json['confirmedOn'] as String),
        methods: [
          for (final name in json['methods'] as List? ?? const [])
            if (PrintMethod.byName(name) case final method?) method,
        ],
        whatsApp: json['whatsApp'] as String?,
        hours: json['hours'] as String?,
        smallestOrder: json['smallestOrder'] as String?,
        price: json['price'] as String?,
        turnaround: json['turnaround'] as String?,
        requirements: switch (json['requirements']) {
          final Map<String, dynamic> json => PrintRequirements.fromJson(json),
          _ => null,
        },
      );

  final DateTime on;
  final List<PrintMethod> methods;
  final String? whatsApp;
  final String? hours;
  final String? smallestOrder;
  final String? price;
  final String? turnaround;
  final PrintRequirements? requirements;
}

/// Why a shop may print on clothes.
enum ClothesHint {
  /// Its own name says so.
  name,

  /// A map lists it as a T-shirt printer, which is often wrong.
  listing,
}

/// A business that prints, as a public map describes it.
@immutable
class PrintShop {
  const PrintShop({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.isRough = false,
    this.address,
    this.phones = const [],
    this.website,
    this.social,
    this.clothes,
    this.namedMethods = const [],
    this.confirmed,
  });

  factory PrintShop.fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? confirmed,
  }) {
    final [latitude, longitude] = (json['at'] as List).cast<num>();
    return PrintShop(
      id: json['id'] as String,
      name: json['name'] as String,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      isRough: json['rough'] as bool? ?? false,
      address: json['address'] as String?,
      phones: (json['phones'] as List? ?? const []).cast(),
      website: _link(json['website']),
      social: _link(json['social']),
      clothes: ClothesHint.values
          .where((hint) => hint.name == json['clothes'])
          .firstOrNull,
      namedMethods: [
        for (final name in json['methods'] as List? ?? const [])
          if (PrintMethod.byName(name) case final method?) method,
      ],
      confirmed: confirmed == null ? null : ConfirmedFacts.fromJson(confirmed),
    );
  }

  static Uri? _link(Object? link) {
    final url = link is String ? Uri.tryParse(link) : null;
    return url != null && (url.isScheme('https') || url.isScheme('http'))
        ? url
        : null;
  }

  final String id;
  final String name;
  final double latitude;
  final double longitude;

  /// Whether the place is only somewhere in its city, so that a distance would
  /// be wrong.
  final bool isRough;
  final String? address;

  /// With the code of the country, such as +20.
  final List<String> phones;
  final Uri? website;

  /// Its page on Facebook or Instagram.
  final Uri? social;
  final ClothesHint? clothes;

  /// What its name mentions. The shop has to confirm it.
  final List<PrintMethod> namedMethods;

  /// Null as long as nobody has asked the shop.
  final ConfirmedFacts? confirmed;

  bool get isForClothes =>
      clothes != null ||
      (confirmed?.methods.any((method) => method != PrintMethod.uv) ?? false);

  /// What the shop confirmed, or else what its name mentions.
  List<PrintMethod> get methods => confirmed?.methods.isNotEmpty ?? false
      ? confirmed!.methods
      : namedMethods;
}
