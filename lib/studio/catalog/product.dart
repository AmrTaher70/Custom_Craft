import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

// What the catalog says about products. CATALOG.md explains every field, and how
// to add a product without changing any code.

/// How a cloth looks. This is a look, not a promise about the real material.
class Fabric {
  const Fabric({
    required this.id,
    required this.name,
    required this.texture,
    required this.tileMetres,
    required this.roughness,
    required this.bump,
    this.shine = _clothShine,
  });

  factory Fabric.fromJson(Map<String, dynamic> json) => Fabric(
        id: json['id'] as String,
        name: json['name'] as String,
        texture: json['texture'] as String,
        tileMetres: (json['tileMetres'] as num).toDouble(),
        roughness: (json['roughness'] as num).toDouble(),
        bump: (json['bump'] as num).toDouble(),
        shine: (json['shine'] as num? ?? _clothShine).toDouble(),
      );

  final String id;
  final String name;
  final String texture;

  /// How much cloth one texture tile covers.
  final double tileMetres;
  final double roughness;
  final double bump;

  /// How much light it reflects, from 0 to 1. Cloth hardly shines, because that
  /// makes dark colours grey.
  final double shine;

  static const _clothShine = 0.1;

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
    required this.extent,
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
        fit: json['fit'] as String? ?? json['name'] as String,
        model: json['model'] as String,
        modelVersion: json['modelVersion'] as int,
        extent: Vector3.array([
          for (final metres in json['extent'] as List)
            (metres as num).toDouble(),
        ]),
        picture: json['picture'] as String,
        chestHeight: (json['chestHeight'] as num? ?? 0).toDouble(),
        chestSide: (json['chestSide'] as num? ?? 0).toDouble(),
        overlays: (json['overlays'] as Map? ?? {}).cast<String, String>(),
        measurements: {
          for (final MapEntry(:key, :value)
              in (json['measurements'] as Map? ?? {}).entries)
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

  /// The width, height and depth of the model, in metres.
  final Vector3 extent;
  final String picture;

  /// The model as [StudioCamera.entrance] sees it in a square view, in the
  /// product's first colour. It is shown until the model itself is there.
  String get entrancePicture => picture.replaceFirst('.webp', '_entrance.webp');

  /// Where new prints go, in metres above the middle of the model.
  final double chestHeight;

  /// How far from the middle new prints go on the front, to miss a zip.
  final double chestSide;

  /// See [Garment.overlays].
  final Map<String, String> overlays;

  /// Centimetres of the real product for each size, by the keys of
  /// [Product.measures]. Empty until someone has measured it. Never fill this with guesses.
  final Map<String, Map<String, num>> measurements;
}

/// The photos of a product from two sides, for the 2D editor.
class ProductPhotos {
  const ProductPhotos({
    required this.front,
    required this.back,
    required this.frontGrey,
    required this.backGrey,
  });

  factory ProductPhotos.fromJson(Map<String, dynamic> json) => ProductPhotos(
        front: json['front'] as String,
        back: json['back'] as String,
        frontGrey: json['frontGrey'] as int,
        backGrey: json['backGrey'] as int,
      );

  final String front;
  final String back;

  /// How bright the cloth is in the grey pictures, from 0 to 255. A chosen
  /// colour is seen as it is once this has been taken out.
  final int frontGrey;
  final int backGrey;

  /// Each side's picture and how bright its cloth is.
  List<(String, int)> get sides => [(front, frontGrey), (back, backGrey)];
}

/// How the pictures of a design are made unless the user chooses otherwise.
class ExportSettings {
  const ExportSettings({
    this.sides = const [ProductSide.front, ProductSide.back],
    this.height = 2048,
  });

  factory ExportSettings.fromJson(Map<String, dynamic> json) => ExportSettings(
        sides: _sides(json['sides']) ?? const ExportSettings().sides,
        height: json['height'] as int? ?? const ExportSettings().height,
      );

  final List<ProductSide> sides;

  /// In pixels.
  final int height;
}

List<ProductSide>? _sides(Object? json) => json == null
    ? null
    : [
        for (final side in json as List)
          ProductSide.values.byName(side as String),
      ];

/// Products that are shown together.
class ProductCategory {
  const ProductCategory({required this.id, required this.name});

  factory ProductCategory.fromJson(Map<String, dynamic> json) =>
      ProductCategory(id: json['id'] as String, name: json['name'] as String);

  final String id;
  final String name;
}

/// How online shops name a product, to find similar ones there.
class ShopWords {
  const ShopWords({required this.words, required this.titles, this.gender});

  factory ShopWords.fromJson(Map<String, dynamic> json) => ShopWords(
        words: json['words'] as String,
        titles: (json['titles'] as List).cast<String>(),
        gender: json['gender'] as String?,
      );

  /// What to search for.
  final String words;

  /// One of these is in the title of every product of this kind.
  final List<String> titles;

  /// "female" or "male" for products that are made for one of them.
  final String? gender;
}

/// A blank item the user can decorate.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.picture,
    required this.isHidden,
    required this.photos,
    required this.styles,
    required this.fabrics,
    required this.colors,
    required this.sizes,
    required this.measures,
    required this.sides,
    required this.export,
    required this.shopping,
    this.fabricTitle = _cloth,
    this.printScale = 1,
  });

  /// [fabrics] are all that the catalog has, by id.
  factory Product.fromJson(
    Map<String, dynamic> json, {
    required Map<String, Fabric> fabrics,
  }) {
    List<T> list<T>(String key) => (json[key] as List? ?? []).cast<T>();
    final photos = switch (json['photos']) {
      final Map<String, dynamic> photos => ProductPhotos.fromJson(photos),
      _ => null,
    };
    final styles = [
      for (final style in list<Map<String, dynamic>>('styles'))
        ProductStyle.fromJson(style),
    ];
    final product = Product(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      picture: json['picture'] as String? ??
          (styles.isEmpty ? photos!.front : styles.first.picture),
      isHidden: json['hidden'] as bool? ?? false,
      photos: photos,
      styles: styles,
      fabrics: [for (final id in list<String>('fabrics')) fabrics[id]!],
      colors: [for (final hex in list<String>('colors')) colorFromHex(hex)],
      sizes: list('sizes'),
      measures: (json['measures'] as Map?)?.cast() ?? _clothingMeasures,
      sides: _sides(json['sides']) ?? ProductSide.values,
      export: ExportSettings.fromJson(
        json['export'] as Map<String, dynamic>? ?? {},
      ),
      shopping: switch (json['shopping']) {
        final Map<String, dynamic> shopping => ShopWords.fromJson(shopping),
        _ => ShopWords(
            words: json['name'] as String,
            titles: [json['name'] as String],
          ),
      },
      fabricTitle: json['fabricTitle'] as String? ?? _cloth,
      printScale: (json['printScale'] as num? ?? 1).toDouble(),
    );
    if (product.is3D && (product.fabrics.isEmpty || product.colors.isEmpty)) {
      throw FormatException('${product.id} needs a fabric and a color');
    }
    return product;
  }

  static const _clothingMeasures = {
    'width': 'Width',
    'length': 'Length',
    'sleeve': 'Sleeve',
  };

  final String id;
  final String name;

  /// The id of its [ProductCategory].
  final String category;

  /// For the lists of products.
  final String picture;

  /// Whether nobody can start a new design on it. Old designs still open.
  final bool isHidden;

  /// Null when there is only a 3D model.
  final ProductPhotos? photos;

  /// Each has a 3D model. Empty for products that only have [photos] so far.
  /// The first style, fabric and colour are the ones a new design starts with.
  final List<ProductStyle> styles;
  final List<Fabric> fabrics;
  final List<Color> colors;

  /// What the choice of [fabrics] is called. A phone cover has a finish.
  final String fabricTitle;

  static const _cloth = 'Fabric';

  /// Whether a print can sink into the threads.
  bool get isCloth => fabricTitle == _cloth;

  /// How large new prints are, compared with those on a shirt for adults.
  final double printScale;

  /// Empty for products that come in one size.
  final List<String> sizes;

  /// What the size guide lists: the name of each measure by its key.
  final Map<String, String> measures;

  /// The sides worth a button and a picture. Flat products have two.
  final List<ProductSide> sides;

  final ExportSettings export;

  final ShopWords shopping;

  bool get is3D => styles.isNotEmpty;

  Fabric fabric(String id) =>
      fabrics.firstWhere((f) => f.id == id, orElse: () => fabrics.first);

  /// Designs from before there were styles have none, which is the first one.
  ProductStyle style(String? id) =>
      styles.firstWhere((s) => s.id == id, orElse: () => styles.first);
}
