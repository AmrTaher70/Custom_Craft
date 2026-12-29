import 'dart:convert';
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog_files.dart';
import 'package:custom_craft/studio/catalog/product.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/foundation.dart';

export 'package:custom_craft/studio/catalog/product.dart';

/// The products of the app and everything that belongs to them.
///
/// They come with the app. When it was built with an address for a catalog on
/// a server, new products arrive without an update of the app.
class Catalog {
  Catalog._({
    required this.categories,
    required this.products,
    required this.featured,
    required this.rib,
    required List<Product> retired,
  }) : _retired = retired;

  /// Reads a catalog. Throws when anything in it is missing or wrong, so that
  /// a mistake on the server never reaches the user. Products of [own] that it
  /// leaves out stay available for old designs.
  factory Catalog.fromJson(Map<String, dynamic> json, {Catalog? own}) {
    if (json['schema'] != schema) {
      throw FormatException('Schema ${json['schema']} instead of $schema');
    }
    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List).cast<Map<String, dynamic>>();

    final fabrics = {
      for (final item in list('fabrics'))
        item['id'] as String: Fabric.fromJson(item),
    };
    final categories = list('categories').map(ProductCategory.fromJson);
    final products = [
      for (final item in list('products'))
        Product.fromJson(item, fabrics: fabrics),
    ];
    final ids = {for (final product in products) product.id};
    if (ids.length != products.length) {
      throw const FormatException('Two products have the same id');
    }
    for (final product in products) {
      if (!categories.any((category) => category.id == product.category)) {
        throw FormatException('${product.id} is in an unknown category');
      }
    }
    return Catalog._(
      categories: categories.toList(),
      products: products,
      featured: products.firstWhere((p) => p.id == json['featured']),
      rib: Fabric.fromJson(json['rib'] as Map<String, dynamic>),
      retired: [
        for (final product in own?.products ?? const <Product>[])
          if (!ids.contains(product.id)) product,
      ],
    );
  }

  /// Goes up when older apps could no longer read the catalog.
  static const schema = 1;

  static const path = 'assets/catalog/products.json';

  static final _current = ValueNotifier<Catalog?>(null);

  /// The catalog of the app. Only read this after [shared] is done.
  static Catalog get current => _current.value!;

  @visibleForTesting
  static set current(Catalog catalog) => _current.value = catalog;

  /// Tells when newer products arrive from the server.
  static Listenable get changes => _current;

  static Future<Catalog>? _loading;

  /// Loads the catalog once. It does not wait for the server: what the server
  /// had the last time is used first.
  static Future<Catalog> shared() => _loading ??= () async {
        final files = CatalogFiles.shared;
        final own = _read(await files.loadOwn(path));
        _current.value = own;
        if (files.hasServer) {
          _use(await files.loadSaved(path), own);
          files.download(path).then(
            (bytes) async {
              if (_use(bytes, own)) await files.save(path, bytes);
            },
            onError: (Object error) =>
                debugPrint('Could not get new products: $error'),
          );
        }
        return current;
      }();

  static Catalog _read(Uint8List bytes, {Catalog? own}) => Catalog.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
        own: own,
      );

  /// Shows the catalog in [bytes], if it is one.
  static bool _use(Uint8List? bytes, Catalog own) {
    if (bytes == null) return false;
    try {
      _current.value = _read(bytes, own: own);
      return true;
    } catch (error) {
      debugPrint('The catalog from the server cannot be used: $error');
      return false;
    }
  }

  /// Forgets everything, so that a test can start again.
  @visibleForTesting
  static void reset() {
    _loading = null;
    _garments.clear();
    _inks.clear();
  }

  final List<ProductCategory> categories;
  final List<Product> products;

  /// The product that Home shows off.
  final Product featured;

  /// The stretchy knit of collars, cuffs and waistbands.
  final Fabric rib;

  final List<Product> _retired;

  /// What a new design can be made on.
  Iterable<Product> get offered => products.where((p) => !p.isHidden);

  Iterable<Product> get in3D => offered.where((p) => p.is3D);

  /// Null when a design was made on something that this app does not know.
  Product? find(String id) =>
      [...products, ..._retired].where((p) => p.id == id).firstOrNull;

  Product product(String id) =>
      find(id) ?? (throw StateError('There is no product $id'));

  // These stay when a newer catalog arrives. A file never changes its content.
  static final Map<String, Garment> _garments = {};
  static final Map<String, ui.Image> _inks = {};

  Future<Garment> garment(ProductStyle style) async =>
      _garments[style.model] ??= Garment.fromGlb(
        await CatalogFiles.shared.load(style.model),
        overlays: style.overlays,
      );

  /// The [Fabric.printMap] of [fabric]. It belongs to the catalog, so nobody
  /// else may dispose it.
  Future<ui.Image> ink(Fabric fabric) async => _inks[fabric.printMap] ??=
      await CatalogFiles.shared.loadImage(fabric.printMap);
}
