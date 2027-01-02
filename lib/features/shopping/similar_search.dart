import 'dart:async';
import 'dart:ui' as ui;

import 'package:custom_craft/core/color_names.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/design_look.dart';
import 'package:custom_craft/features/shopping/photo_colors.dart';
import 'package:custom_craft/features/shopping/shop_filters.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:flutter/foundation.dart';

/// What the search is doing at this moment. Each lasts exactly as long as the
/// work behind it.
enum SearchStage {
  /// Draws the print apart from the product and measures its colors.
  preparing,

  /// The AI looks at the print and names what it shows.
  understanding,

  /// The shops are asked for everything that could look like it.
  searching,

  /// The photos of what they have are held against the design.
  comparing,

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

  /// The colors of the print, once they are measured.
  List<InkColor> get inks => _pictures?.colors ?? const [];
  DesignLook? _pictures;
  Future<DesignLook>? _drawing;

  /// What the AI sees in the print. Null until it has looked.
  ShopLook? get look => _look;
  ShopLook? _look;

  /// What is looked for. The user may change it.
  String words = '';

  /// The words that come from the design itself.
  String _ownWords = '';
  bool get _hasOwnWords => words.trim() == _ownWords;

  late final ShopFilters start = ShopFilters(product: design.product);
  late ShopFilters _filters = start;
  ShopFilters get filters => _filters;

  /// What resembles the design, best first. Without the comparison, all.
  final List<ShopItem> _items = [];

  /// What has only something in common with it.
  final List<ShopItem> _looser = [];
  final Map<(String, String), ShopMatch> _matches = {};

  /// Whether [_looser] is shown as well. The user decides that.
  bool _isBroad = false;
  bool get isBroad => _isBroad;
  bool get hasLooser => !_isBroad && _looser.isNotEmpty;

  /// How many photos were held against the design.
  int get compared => _compared;
  int _compared = 0;

  List<ShopItem> get items => [
        for (final item in [..._items, if (_isBroad) ..._looser])
          if (_filters.sellers.isEmpty ||
              _filters.sellers.contains(item.seller))
            item,
      ];

  /// Why [item] is there. Null when its photo was not compared.
  ShopMatch? matchOf(ShopItem item) => _matches[(item.source, item.id)];

  Set<String> get sellers => {
        for (final item in [..._items, if (_isBroad) ..._looser])
          if (item.seller != null) item.seller!,
      };

  ShopPage? _last;
  ShopPage? get last => _last;
  bool get hasMore => _last?.next != null;

  String? _problem;
  String? get problem => _problem;

  bool _isDisposed = false;

  /// Goes up with every search, so that late answers of an older one are left.
  int _round = 0;

  String? get color => design.color == null ? null : colorName(design.color!);

  String wordsFor(Product? product) => [
        _look?.search ?? '',
        product?.shopping.words ?? '',
      ].where((words) => words.isNotEmpty).join(' ');

  bool _isOld(int round) => _isDisposed || round != _round;

  void _enter(SearchStage? stage) {
    _stage = stage;
    notifyListeners();
  }

  /// The first search for the design, from its picture on.
  Future<void> begin(UserPlace place) {
    words = _ownWords;
    _isBroad = false;
    return find(place);
  }

  /// Searches again, for instance with other [words].
  Future<void> find(UserPlace place) async {
    final round = ++_round;
    _items.clear();
    _looser.clear();
    _matches.clear();
    _compared = 0;
    _last = null;
    await _find(place, round);
  }

  /// Goes on where the last search ended.
  Future<void> findMore(UserPlace place) async {
    if (isSearching || !hasMore) return;
    await _find(place, ++_round, next: _last!.next);
  }

  /// Also shows what only has something in common with the design. Looks at
  /// every kind of product when there is no such thing.
  Future<void> broaden(UserPlace place) async {
    _isBroad = true;
    if (items.isNotEmpty) return notifyListeners();
    await changeFilters(_filters.copyWith(product: () => null), place);
  }

  Future<void> changeFilters(ShopFilters filters, UserPlace place) async {
    final old = _filters;
    _filters = filters;
    if (_hasOwnWords) words = _ownWords = wordsFor(filters.product);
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

  /// Everything that the shops need to know of the design.
  Future<ShopDesign?> _understand(int round) async {
    _enter(SearchStage.preparing);
    final pictures = await (_drawing ??= DesignLook.of(design));
    if (_isOld(round)) return null;
    _pictures = pictures;
    final sent = pictures.forShops(design);
    final needsLook = _filters.comparesPicture || words.trim().isEmpty;
    if (_look == null && needsLook) {
      _enter(SearchStage.understanding);
      final look = await shops.describe(sent);
      if (_isOld(round)) return null;
      _look = look;
      if (_hasOwnWords) words = _ownWords = wordsFor(_filters.product);
    }
    return sent;
  }

  Future<void> _find(UserPlace place, int round, {String? next}) async {
    _problem = null;
    try {
      final sent = await _understand(round);
      if (sent == null) return;
      _enter(SearchStage.searching);
      final filters = _filters;
      final look = filters.comparesPicture ? _look : null;
      final page = await shops.search(
        ShopWish(
          // The server makes several searches of the look.
          words: look != null && _hasOwnWords ? '' : words.trim(),
          look: look,
          design: look == null
              ? null
              : ShopDesign(
                  whole: sent.whole,
                  product: filters.product?.shopping.words ?? '',
                  cloth: sent.cloth,
                ),
          countryCode: place.countryCode,
          currency: place.currency,
          titles: filters.product?.shopping.titles ?? const [],
          gender: filters.product?.shopping.gender,
          picture: look == null ? null : sent.whole,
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
      final known = {
        for (final item in [..._items, ..._looser]) (item.source, item.id),
      };
      final found = [
        for (final item in page.items)
          if (known.add((item.source, item.id))) item,
      ];
      if (look == null) {
        _items.addAll(found);
      } else {
        await _compare(sent, look, found, round);
        if (_isOld(round)) return;
      }
      _last = page;
      if (next == null && items.isNotEmpty) {
        _enter(SearchStage.receiving);
        await loadPhotos(items);
      }
    } on ShopException catch (error) {
      if (_isOld(round)) return;
      _problem = error.message;
    } catch (error) {
      debugPrint('Could not search for the design: $error');
      if (_isOld(round)) return;
      _drawing = null;
      _problem = 'Your design could not be prepared. Please try again.';
    }
    if (_isOld(round)) return;
    _enter(null);
  }

  /// Keeps only what resembles the design. The words of a shop do not count
  /// here, only its photo.
  Future<void> _compare(
    ShopDesign sent,
    ShopLook look,
    List<ShopItem> found,
    int round,
  ) async {
    final photos = [
      for (final item in found)
        if (item.picture != null) item,
    ].take(ShopSearch.mostCompared).toList();
    if (photos.isEmpty) return;
    _comparing = photos.length;
    _enter(SearchStage.comparing);
    final colors = <ShopItem, ColorMatch>{};
    if (inks.isNotEmpty) {
      await Future.wait([
        for (final item in photos)
          () async {
            if (await _colorsOf(item) case final match?) colors[item] = match;
          }(),
      ]);
      if (_isOld(round)) return;
      if (colors.isEmpty) throw const ShopException(_noPhotos);
      // The AI need not look at what has other colors, or no print.
      photos.removeWhere((item) => colors[item]?.isWrong ?? true);
    }
    final matches = photos.isEmpty
        ? const <String, ShopMatch>{}
        : await shops.compare(sent, look, photos);
    if (_isOld(round)) return;
    _compared += _comparing;
    final alike = [
      for (final item in photos)
        if (matches[item.id] case final match?)
          (item, _withColors(match, colors[item])),
    ]..sort((a, b) => b.$2.fit.compareTo(a.$2.fit));
    for (final (item, match) in alike) {
      _matches[(item.source, item.id)] = match;
      (match.isStrong ? _items : _looser).add(item);
    }
  }

  static const _noPhotos = 'The photos of the products could not be loaded, so '
      'nothing could be compared with your design. Please try again.';

  /// Null if the photo cannot be read.
  Future<ColorMatch?> _colorsOf(ShopItem item) async {
    try {
      final bytes = await shops.photoOf(item);
      if (bytes == null) return null;
      final codec = await ui.instantiateImageCodec(bytes);
      final photo = (await codec.getNextFrame()).image;
      final match = await matchColors(inks, photo);
      photo.dispose();
      codec.dispose();
      return match;
    } catch (error) {
      debugPrint('Could not measure a photo: $error');
      return null;
    }
  }

  /// What the AI thinks of a product, checked with its measured [colors].
  ShopMatch _withColors(ShopMatch match, ColorMatch? colors) {
    if (colors == null) return match;
    final cloth = design.color;
    return ShopMatch(
      fit: match.fit + 2 * colors.score,
      isStrong: match.isStrong &&
          (colors.isStrong || colors.isPossible && match.colors >= 1.5),
      colors: match.colors,
      reasons: [
        if (colors.reason case final reason?) reason,
        ...match.reasons,
        if (cloth != null && colors.hasCloth(cloth))
          'Same ${colorName(cloth).toLowerCase()} base',
      ].take(3).toList(),
    );
  }

  /// How many photos are being held against the design now.
  int get comparing => _comparing;
  int _comparing = 0;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
