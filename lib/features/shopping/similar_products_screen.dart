import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/color_names.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/location/location_sheet.dart';
import 'package:custom_craft/features/shopping/design_subject.dart';
import 'package:custom_craft/features/shopping/search_picture.dart';
import 'package:custom_craft/features/shopping/shop_filters.dart';
import 'package:custom_craft/features/shopping/shop_item_card.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:custom_craft/widgets/site_row.dart';
import 'package:custom_craft/widgets/wide_content.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _otherSites = <Site>[
  (
    name: 'Google Lens',
    logo: AssetsData.googleLensLogo,
    url: 'https://lens.google.com',
    isLogoWhite: false,
  ),
  (
    name: 'Shein',
    logo: AssetsData.sheIn,
    url: 'https://m.shein.com/pdsearch/hoodie/',
    isLogoWhite: true,
  ),
  (
    name: 'Bing',
    logo: AssetsData.bingLogo,
    url: 'https://www.bing.com/visualsearch',
    isLogoWhite: false,
  ),
];

/// Products of real shops that look like a finished design. Buying happens in
/// the shops.
class SimilarProductsScreen extends StatefulWidget implements WidePage {
  const SimilarProductsScreen({super.key, required this.design});

  final DesignSubject design;

  @override
  State<SimilarProductsScreen> createState() => _SimilarProductsScreenState();
}

class _SimilarProductsScreenState extends State<SimilarProductsScreen> {
  late final _search = context.read<ShopSearch>();
  final _words = TextEditingController();

  /// What is printed on the design, in the words of the AI.
  String _print = '';
  Future<Uint8List>? _picture;

  late final ShopFilters _start = ShopFilters(product: widget.design.product);
  late ShopFilters _filters = _start;

  final List<ShopItem> _items = [];
  ShopPage? _last;
  String? _problem;
  bool _isSearching = false;

  /// Goes up with every search, so that late answers of an older one are left.
  int _round = 0;

  String? get _color =>
      widget.design.color == null ? null : colorName(widget.design.color!);

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  String _wordsFor(Product? product) => [
        _print,
        if (_color != null) _color!.toLowerCase(),
        product?.shopping.words ?? '',
      ].where((words) => words.isNotEmpty).join(' ');

  /// The first search, after the place is known.
  Future<void> _begin() async {
    final location = context.read<LocationModel>();
    if (location.place == null) {
      if (await chooseLocation(context) == null || !mounted) return;
    }
    setState(() {
      _isSearching = true;
      _problem = null;
    });
    try {
      final picture = await (_picture ??= searchPicture(widget.design.image));
      _print = await _search.describe(picture);
    } on ShopException catch (error) {
      // The colour and the product are enough to search.
      debugPrint('Could not describe the design: ${error.message}');
    } catch (error) {
      debugPrint('Could not prepare the picture: $error');
      _picture = null;
      _filters = _filters.copyWith(comparesPicture: false);
    }
    if (!mounted) return;
    _words.text = _wordsFor(_filters.product);
    if (_words.text.isEmpty) _words.text = 'custom print';
    await _find();
  }

  Future<void> _find({bool isMore = false}) async {
    final place = context.read<LocationModel>().place!;
    final words = _words.text.trim();
    if (words.isEmpty || isMore && _isSearching) return;
    final round = ++_round;
    final next = isMore ? _last!.next : null;
    setState(() {
      _isSearching = true;
      _problem = null;
      if (!isMore) {
        _items.clear();
        _last = null;
      }
    });
    try {
      final filters = _filters;
      final page = await _search.search(
        ShopWish(
          words: words,
          countryCode: place.countryCode,
          currency: place.currency,
          titles: filters.product?.shopping.titles ?? const [],
          gender: filters.product?.shopping.gender,
          picture: filters.comparesPicture ? await _picture : null,
          color: filters.hasSameColor ? _color : null,
          minPrice: filters.minPrice,
          maxPrice: filters.maxPrice,
          shipsHere: filters.shipsHere,
          isLocal: filters.isLocal,
          inStock: filters.inStock,
        ),
        next: next,
      );
      if (!mounted || round != _round) return;
      final known = {for (final item in _items) (item.source, item.id)};
      setState(() {
        _last = page;
        _items.addAll(
          page.items.where((item) => known.add((item.source, item.id))),
        );
        _isSearching = false;
      });
    } on ShopException catch (error) {
      if (!mounted || round != _round) return;
      setState(() {
        _problem = error.message;
        _isSearching = false;
      });
    }
  }

  List<ShopItem> get _shown => _filters.sellers.isEmpty
      ? _items
      : [
          for (final item in _items)
            if (_filters.sellers.contains(item.seller)) item,
        ];

  Future<void> _changePlace() async {
    final old = context.read<LocationModel>().place;
    final place = await chooseLocation(context);
    if (place == null || !mounted || !_hasBegun) return;
    // The shops only look at the country.
    if (place.countryCode == old?.countryCode) return;
    _filters = _filters.forNewPlace();
    _find();
  }

  Future<void> _changeFilters() async {
    FocusScope.of(context).unfocus();
    final old = _filters;
    final filters = await chooseShopFilters(
      context,
      filters: old,
      start: _start,
      place: context.read<LocationModel>().place!,
      sellers: {
        for (final item in _items)
          if (item.seller != null) item.seller!,
      }.toList()
        ..sort(),
      color: _color,
    );
    if (filters == null || !mounted) return;
    setState(() => _filters = filters);
    if (old.product?.id != filters.product?.id &&
        _words.text.trim() == _wordsFor(old.product)) {
      _words.text = _wordsFor(filters.product);
    }
    // Shops are chosen from what is already there.
    final isNew = filters.copyWith(
            sellers: const {}).changesFrom(old.copyWith(sellers: const {})) >
        0;
    final hasNewPrice =
        old.minPrice != filters.minPrice || old.maxPrice != filters.maxPrice;
    if (isNew || hasNewPrice) {
      _filters = filters.copyWith(sellers: const {});
      _find();
    }
  }

  void _alsoUnconfirmed() {
    _filters = _filters.copyWith(shipsHere: false);
    _find();
  }

  bool get _hasBegun =>
      _isSearching || _last != null || _problem != null || _items.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final place = context.watch<LocationModel>().place;
    return Scaffold(
      appBar: const PageAppBar(
        title: 'Similar products',
        leading: AppBackButton(),
      ),
      body: SafeArea(
        child: NotificationListener<ScrollNotification>(
          onNotification: (scroll) {
            if (scroll.metrics.axis == Axis.vertical &&
                scroll.metrics.extentAfter < 400 &&
                _last?.next != null &&
                _problem == null &&
                _shown.isNotEmpty) {
              _find(isMore: true);
            }
            return false;
          },
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (_hasBegun && place != null)
                ..._results(place)
              else
                SliverToBoxAdapter(child: WideContent(child: _intro(place))),
              const SliverToBoxAdapter(
                child: WideContent(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: Gaps.l),
                    child: _Elsewhere(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _intro(UserPlace? place) {
    if (!_search.isSetUp) {
      return const Padding(
        padding: EdgeInsets.only(top: Gaps.m),
        child: Text(
          'Searching shops is not set up in this version of the app.',
          style: AppTextStyles.small,
        ),
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Gaps.s),
            SizedBox(
              height: 220,
              child: Image.memory(
                widget.design.image,
                semanticLabel: 'Your design',
              ),
            ),
            const SizedBox(height: Gaps.m),
            const Text(
              'Find products in online shops that look like your design.',
              textAlign: TextAlign.center,
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: Gaps.m),
            if (place != null) ...[
              _PlaceButton(place: place, onTap: _changePlace),
              const SizedBox(height: Gaps.s),
            ],
            ElevatedButton(
              onPressed: _begin,
              child: Text(
                place == null ? 'Choose where you live' : 'Find products',
              ),
            ),
            const SizedBox(height: Gaps.s),
            const Text(
              'The picture of your design and your country are sent to the '
              'search. Your city stays on your device.',
              textAlign: TextAlign.center,
              style: AppTextStyles.small,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(UserPlace place) {
    final shown = _shown;
    return [
      SliverToBoxAdapter(child: WideContent(child: _searchBar(place))),
      if (shown.isNotEmpty)
        SliverToBoxAdapter(child: WideContent(child: _about())),
      SliverLayoutBuilder(
        builder: (context, constraints) {
          final width =
              math.min(constraints.crossAxisExtent, WideContent.maxWidth) -
                  Gaps.m * 2;
          final side = (constraints.crossAxisExtent - width) / 2;
          final isLarge = MediaQuery.textScalerOf(context).scale(1) > 1.5;
          final columns = math.max(isLarge ? 1 : 2, width ~/ 220);
          final cardWidth = (width - Gaps.m * (columns - 1)) / columns;
          return SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: side),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: Gaps.m,
                mainAxisSpacing: Gaps.m,
                mainAxisExtent: ShopItemCard.heightFor(context, cardWidth),
              ),
              itemCount: shown.length,
              itemBuilder: (context, i) => ShopItemCard(
                item: shown[i],
                countryName: place.countryName,
                onOpen: () => openSite(
                  context,
                  shown[i].url,
                  shown[i].seller ?? 'the shop',
                ),
              ),
            ),
          );
        },
      ),
      SliverToBoxAdapter(child: WideContent(child: _status(place, shown))),
    ];
  }

  Widget _searchBar(UserPlace place) {
    final changes = _filters.changesFrom(_start);
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.s, bottom: Gaps.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: Gaps.s,
            children: [
              SizedBox.square(
                dimension: 48,
                child: Image.memory(
                  widget.design.image,
                  semanticLabel: 'Your design',
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _words,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _find(),
                  maxLength: 200,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'What to look for',
                    suffixIcon: IconButton(
                      tooltip: 'Search',
                      icon: const Icon(Icons.search_rounded),
                      onPressed: _find,
                    ),
                    filled: true,
                    fillColor: AppColors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Gaps.s),
          Row(
            spacing: Gaps.s,
            children: [
              Expanded(child: _PlaceButton(place: place, onTap: _changePlace)),
              OutlinedButton.icon(
                onPressed: _changeFilters,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  backgroundColor: AppColors.card,
                ),
                icon: const Icon(Icons.tune_rounded, size: 20),
                label: Text(changes == 0 ? 'Filters' : 'Filters ($changes)'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Where the products are from, and how they got their order.
  Widget _about() {
    final page = _last;
    if (page == null) return const SizedBox.shrink();
    final time = TimeOfDay.fromDateTime(page.checkedAt.toLocal());
    final names = page.sources
        .where((source) => !source.hasFailed)
        .map((source) => source.name)
        .join(', ');
    final failed = page.sources
        .where((source) => source.hasFailed)
        .map((source) => source.name)
        .join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.m),
      child: Text(
        'From $names, closest match first. Prices checked at '
        '${time.format(context)}.'
        '${failed.isEmpty ? '' : ' $failed did not answer.'}'
        '${_items.any((item) => item.isSponsored) ? '' : ' No paid places.'}',
        style: AppTextStyles.small,
      ),
    );
  }

  Widget _status(UserPlace place, List<ShopItem> shown) {
    if (_problem case final problem?) {
      return _Note(
        text: problem,
        action: 'Try again',
        onAction: () => _last == null ? _find() : _find(isMore: true),
      );
    }
    if (_isSearching) {
      return Padding(
        padding: const EdgeInsets.all(Gaps.l),
        child: Column(
          spacing: Gaps.m,
          children: [
            const CircularProgressIndicator(),
            if (_items.isEmpty)
              const Text(
                'Looking for products like yours…',
                style: AppTextStyles.small,
              ),
          ],
        ),
      );
    }
    final hasMore = _last?.next != null;
    if (shown.isEmpty && _filters.sellers.isEmpty && _filters.shipsHere) {
      return _Note(
        text: 'No shop confirmed that it delivers something like this to '
            '${place.countryName}. Try other words, or also look at shops '
            'that did not confirm it.',
        action: 'Show those too',
        onAction: _alsoUnconfirmed,
      );
    }
    if (shown.isEmpty && !hasMore) {
      return const _Note(
        text: 'Nothing like this was found. Try fewer or other words, or '
            'change the filters.',
      );
    }
    if (hasMore) {
      return _Note(
        text: shown.isEmpty ? 'Nothing on this page of the results.' : null,
        action: 'Show more',
        onAction: () => _find(isMore: true),
      );
    }
    return const SizedBox.shrink();
  }
}

class _Note extends StatelessWidget {
  const _Note({this.text, this.action, this.onAction});

  final String? text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gaps.l),
      child: Column(
        spacing: Gaps.m,
        children: [
          if (text != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Text(
                text!,
                textAlign: TextAlign.center,
                style: AppTextStyles.small.copyWith(fontSize: 16),
              ),
            ),
          if (action != null)
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

class _PlaceButton extends StatelessWidget {
  const _PlaceButton({required this.place, required this.onTap});

  final UserPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        backgroundColor: AppColors.card,
      ),
      icon: const Icon(Icons.place_outlined, size: 20),
      label: Text(
        place.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        semanticsLabel: 'Change location, now ${place.label}',
      ),
    );
  }
}

/// Searches that the user does alone, in other places.
class _Elsewhere extends StatelessWidget {
  const _Elsewhere();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Search elsewhere', style: AppTextStyles.label),
            Text(
              'Opens another site. You add your picture there.',
              style: AppTextStyles.small,
            ),
            SizedBox(height: Gaps.s),
            SiteRow(sites: _otherSites),
          ],
        ),
      ),
    );
  }
}
