import 'dart:async';
import 'dart:typed_data';

import 'package:custom_craft/core/color_names.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/search_picture.dart';
import 'package:custom_craft/features/shopping/shop_filters.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:flutter/foundation.dart';

/// What the search is doing at this moment. Each lasts exactly as long as the
/// work behind it.
enum SearchStage {
  /// Cuts out the picture of the design and makes it small enough to send.
  preparing,

  /// The AI looks at the picture and names what is printed on it.
  understanding,

  /// The shops are asked.
  searching,

  /// The photos of the first products are loaded.
  receiving,
}

/// Finds products that look like a design. Knows nothing about the page.
class SimilarSearch extends ChangeNotifier {
  SimilarSearch({
    required this.shops,
    required this.design,
    required this.loadPhotos,
  });

  final ShopSearch shops;
  final DesignSubject design;

  /// Gets the photos of the first products ready to be shown.
  final Future<void> Function(List<ShopItem> items) loadPhotos;

  SearchStage? _stage;

  /// Null when nothing is being searched.
  SearchStage? get stage => _stage;
  bool get isSearching => _stage != null;

  /// What is printed on the design, in the words of the AI. Empty when it could
  /// not tell.
  String graphic = '';
  String words = '';

  late final ShopFilters start = ShopFilters(product: design.product);
  late ShopFilters _filters = start;
  ShopFilters get filters => _filters;

  final List<ShopItem> _items = [];
  List<ShopItem> get items => _filters.sellers.isEmpty
      ? _items
      : [
          for (final item in _items)
            if (_filters.sellers.contains(item.seller)) item,
        ];

  Set<String> get sellers => {
        for (final item in _items)
          if (item.seller != null) item.seller!,
      };

  ShopPage? _last;
  ShopPage? get last => _last;
  bool get hasMore => _last?.next != null;

  String? _problem;
  String? get problem => _problem;

  Future<Uint8List>? _picture;
  bool _isDisposed = false;

  /// Goes up with every search, so that late answers of an older one are left.
  int _round = 0;

  String? get color => design.color == null ? null : colorName(design.color!);

  String wordsFor(Product? product) => [
        graphic,
        if (color != null) color!.toLowerCase(),
        product?.shopping.words ?? '',
      ].where((words) => words.isNotEmpty).join(' ');

  bool _isOld(int round) => _isDisposed || round != _round;

  void _enter(SearchStage? stage) {
    _stage = stage;
    notifyListeners();
  }

  /// The first search for the design, from its picture on.
  Future<void> begin(UserPlace place) async {
    final round = ++_round;
    _problem = null;
    _clear();
    _enter(SearchStage.preparing);
    try {
      final picture = await (_picture ??= searchPicture(design.image));
      if (_isOld(round)) return;
      _enter(SearchStage.understanding);
      graphic = await shops.describe(picture);
    } on ShopException catch (error) {
      // The colour and the product are enough to search.
      debugPrint('Could not describe the design: ${error.message}');
    } catch (error) {
      debugPrint('Could not prepare the picture: $error');
      _picture = null;
      _filters = _filters.copyWith(comparesPicture: false);
    }
    if (_isOld(round)) return;
    words = wordsFor(_filters.product);
    if (words.isEmpty) words = 'custom print';
    await _find(place, round);
  }

  /// Searches again, for instance with other [words].
  Future<void> find(UserPlace place) async {
    if (words.trim().isEmpty) return;
    final round = ++_round;
    _problem = null;
    _clear();
    await _find(place, round);
  }

  Future<void> findMore(UserPlace place) async {
    if (isSearching || !hasMore) return;
    _problem = null;
    await _find(place, ++_round, next: _last!.next);
  }

  Future<void> changeFilters(ShopFilters filters, UserPlace place) async {
    final old = _filters;
    _filters = filters;
    if (old.product?.id != filters.product?.id &&
        words.trim() == wordsFor(old.product)) {
      words = wordsFor(filters.product);
    }
    // Shops are chosen from what is already there.
    final isNew = filters.copyWith(
            sellers: const {}).changesFrom(old.copyWith(sellers: const {})) >
        0;
    if (isNew ||
        old.minPrice != filters.minPrice ||
        old.maxPrice != filters.maxPrice) {
      _filters = filters.copyWith(sellers: const {});
      await find(place);
    } else {
      notifyListeners();
    }
  }

  Future<void> changeCountry(UserPlace place) {
    _filters = _filters.forNewPlace();
    return find(place);
  }

  /// Leaves the search. Answers that are still on their way are ignored.
  void cancel() {
    _round++;
    _enter(null);
  }

  void _clear() {
    _items.clear();
    _last = null;
  }

  Future<void> _find(UserPlace place, int round, {String? next}) async {
    _enter(SearchStage.searching);
    try {
      final filters = _filters;
      final page = await shops.search(
        ShopWish(
          words: words.trim(),
          countryCode: place.countryCode,
          currency: place.currency,
          titles: filters.product?.shopping.titles ?? const [],
          gender: filters.product?.shopping.gender,
          picture: filters.comparesPicture ? await _picture : null,
          color: filters.hasSameColor ? color : null,
          minPrice: filters.minPrice,
          maxPrice: filters.maxPrice,
          shipsHere: filters.shipsHere,
          isLocal: filters.isLocal,
          inStock: filters.inStock,
        ),
        next: next,
      );
      if (_isOld(round)) return;
      final known = {for (final item in _items) (item.source, item.id)};
      _last = page;
      _items.addAll(
        page.items.where((item) => known.add((item.source, item.id))),
      );
      if (next == null && _items.isNotEmpty) {
        _enter(SearchStage.receiving);
        await loadPhotos(_items);
      }
    } on ShopException catch (error) {
      if (_isOld(round)) return;
      _problem = error.message;
    }
    if (_isOld(round)) return;
    _enter(null);
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
