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

  String get normalMap => '${texture}_normal.png';

  /// Its transparency says how much ink the cloth takes.
  String get printMap => '${texture}_print.png';
}

/// A product that can be designed in 3D.
class StudioProduct {
  const StudioProduct({
    required this.id,
    required this.name,
    required this.model,
    required this.modelVersion,
    required this.fabrics,
    required this.colors,
    required this.overlays,
    required this.chestHeight,
  });

  final String id;
  final String name;
  final String model;
  final int modelVersion;

  /// The first fabric and colour are the ones a new design starts with.
  final List<Fabric> fabrics;
  final List<Color> colors;
  final Map<String, String> overlays;

  /// Where new prints go, in metres above the middle of the model.
  final double chestHeight;

  Fabric fabric(String id) =>
      fabrics.firstWhere((f) => f.id == id, orElse: () => fabrics.first);
}

/// The products of assets/catalog/products.json and their models.
class Catalog {
  Catalog._(this.products, this.rib, this._bundle);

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
            model: item['model'] as String,
            modelVersion: item['modelVersion'] as int,
            fabrics: [for (final id in item['fabrics'] as List) fabrics[id]!],
            colors: [
              for (final color in item['colors'] as List)
                colorFromHex(color as String),
            ],
            chestHeight: (item['chestHeight'] as num).toDouble(),
            overlays: (item['overlays'] as Map? ?? {}).cast<String, String>(),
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

  Future<Garment> garment(StudioProduct product) async =>
      _garments[product.id] ??= Garment.fromGlb(
        Uint8List.sublistView(await _bundle.load(product.model)),
        overlays: product.overlays,
      );
}
