import 'dart:convert';

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/services.dart';

/// How a cloth looks. This is a look, not a promise about the real material.
class Fabric {
  const Fabric({
    required this.id,
    required this.name,
    required this.texture,
    required this.tileMetres,
    required this.roughness,
    required this.bump,
  });

  factory Fabric.fromJson(Map<String, dynamic> json) => Fabric(
        id: json['id'] as String,
        name: json['name'] as String,
        texture: json['texture'] as String,
        tileMetres: (json['tileMetres'] as num).toDouble(),
        roughness: (json['roughness'] as num).toDouble(),
        bump: (json['bump'] as num).toDouble(),
      );

  final String id;
  final String name;
  final String texture;

  /// How much cloth one texture tile covers.
  final double tileMetres;
  final double roughness;
  final double bump;

  String get normalMap => '${texture}_normal.webp';

  /// Its transparency says how much ink the cloth takes.
  String get printMap => '${texture}_print.png';
}

/// One cut of a product, with a model of its own.
class ProductStyle {
  const ProductStyle({
    required this.id,
    required this.name,
    required this.note,
    required this.fit,
    required this.model,
    required this.modelVersion,
    required this.picture,
    required this.chestHeight,
    required this.chestSide,
    required this.overlays,
    required this.measurements,
  });

  factory ProductStyle.fromJson(Map<String, dynamic> json) => ProductStyle(
        id: json['id'] as String,
        name: json['name'] as String,
        note: json['note'] as String,
        fit: json['fit'] as String,
        model: json['model'] as String,
        modelVersion: json['modelVersion'] as int,
        picture: json['picture'] as String,
        chestHeight: (json['chestHeight'] as num).toDouble(),
        chestSide: (json['chestSide'] as num? ?? 0).toDouble(),
        overlays: (json['overlays'] as Map? ?? {}).cast<String, String>(),
        measurements: {
          for (final MapEntry(:key, :value)
              in (json['measurements'] as Map).entries)
            key as String: (value as Map).cast<String, num>(),
        },
      );

  final String id;
  final String name;
  final String note;

  /// How it sits on the body. Styles with the same fit have the same width.
  final String fit;
  final String model;

  /// Goes up when the model's shape changes.
  final int modelVersion;
  final String picture;

  /// Where new prints go, in metres above the middle of the model.
  final double chestHeight;

  /// How far from the middle new prints go on the front, to miss a zip.
  final double chestSide;

  /// See [Garment.overlays].
  final Map<String, String> overlays;

  /// Centimetres of the real product for each size, by [Measure.name]. Empty
  /// until someone has measured it. Never fill this with guesses.
  final Map<String, Map<String, num>> measurements;
}

/// What the size guide lists, measured on a product that lies flat.
enum Measure {
  width('Width'),
  length('Length'),
  sleeve('Sleeve');

  const Measure(this.label);

  final String label;
}

/// A product that can be designed in 3D.
class StudioProduct {
  const StudioProduct({
    required this.id,
    required this.name,
    required this.styles,
    required this.fabrics,
    required this.colors,
    required this.sizes,
  });

  final String id;
  final String name;

  /// The first style, fabric and colour are the ones a new design starts with.
  final List<ProductStyle> styles;
  final List<Fabric> fabrics;
  final List<Color> colors;
  final List<String> sizes;

  Fabric fabric(String id) =>
      fabrics.firstWhere((f) => f.id == id, orElse: () => fabrics.first);

  /// Designs from before there were styles have none, which is the first one.
  ProductStyle style(String? id) =>
      styles.firstWhere((s) => s.id == id, orElse: () => styles.first);
}

/// The products of assets/catalog/products.json and their models.
class Catalog {
  Catalog._(this.products, this.rib, this._bundle);

  static Catalog? _shared;

  /// The catalog of the app, read once. The models that were opened stay in it.
  static Future<Catalog> shared() async => _shared ??= await load();

  static Future<Catalog> load([AssetBundle? bundle]) async {
    final assets = bundle ?? rootBundle;
    final json = jsonDecode(
      await assets.loadString('assets/catalog/products.json'),
    ) as Map<String, dynamic>;
    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List).cast<Map<String, dynamic>>();

    final fabrics = {
      for (final item in list('fabrics')) item['id']: Fabric.fromJson(item),
    };
    return Catalog._(
      [
        for (final item in list('products'))
          StudioProduct(
            id: item['id'] as String,
            name: item['name'] as String,
            styles: [
              for (final style in item['styles'] as List)
                ProductStyle.fromJson(style as Map<String, dynamic>),
            ],
            fabrics: [for (final id in item['fabrics'] as List) fabrics[id]!],
            colors: [
              for (final color in item['colors'] as List)
                colorFromHex(color as String),
            ],
            sizes: (item['sizes'] as List).cast<String>(),
          ),
      ],
      Fabric.fromJson(json['rib'] as Map<String, dynamic>),
      assets,
    );
  }

  final List<StudioProduct> products;

  /// The stretchy knit of collars, cuffs and waistbands.
  final Fabric rib;

  final AssetBundle _bundle;
  final Map<String, Garment> _garments = {};

  StudioProduct product(String id) => products.firstWhere((p) => p.id == id);

  Future<Garment> garment(ProductStyle style) async =>
      _garments[style.model] ??= Garment.fromGlb(
        Uint8List.sublistView(await _bundle.load(style.model)),
        overlays: style.overlays,
      );
}
