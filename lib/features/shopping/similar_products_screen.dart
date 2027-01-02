import 'dart:async';
import 'dart:math' as math;

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/journey/design_stage.dart';
import 'package:custom_craft/features/journey/journey_backdrop.dart';
import 'package:custom_craft/features/location/location_sheet.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/discovery_scene.dart';
import 'package:custom_craft/features/shopping/shop_filters.dart';
import 'package:custom_craft/features/shopping/shop_item_card.dart';
import 'package:custom_craft/features/shopping/similar_search.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/page_note.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:custom_craft/widgets/site_row.dart';
import 'package:custom_craft/widgets/wide_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

enum _Scene {
  /// The design in its studio, before anything is sent.
  creation,

  /// The search.
  discovery,

  /// The studio becomes a shop window.
  change,
  gallery,
}

/// From a finished design to products of real shops that look like it. Buying
/// happens in the shops.
class SimilarProductsScreen extends StatefulWidget implements WidePage {
  const SimilarProductsScreen({super.key, required this.design});

  final DesignSubject design;

  @override
  State<SimilarProductsScreen> createState() => _SimilarProductsScreenState();
}

class _SimilarProductsScreenState extends State<SimilarProductsScreen>
    with TickerProviderStateMixin {
  late final _search = SimilarSearch(
    shops: context.read<ShopSearch>(),
    design: widget.design,
    loadPhotos: _loadPhotos,
  )..addListener(_follow);

  final _words = TextEditingController();
  final _camera = ValueNotifier(StudioCamera.entrance);

  _Scene _scene = _Scene.creation;
  SearchStage _lastStage = SearchStage.preparing;

  /// Turns the design slowly. It stops when somebody touches it.
  late final _sway = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..addListener(_turn);

  late final _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );

  /// The places on the ring whose photo is there.
  final Set<int> _arrived = {};

  final _photoKeys =
      List.generate(DiscoveryLayout.mostThumbs, (_) => GlobalKey());
  final _designKey = GlobalKey();
  final _pageKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (isStill(context)) {
      _sway.stop();
      _camera.value = const StudioCamera();
    } else if (_sway.isDismissed) {
      // Once. A phone should not work for a page that only waits.
      _sway.forward();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _words.dispose();
    _camera.dispose();
    _sway.dispose();
    _change.dispose();
    super.dispose();
  }

  /// To and fro before the search, and once around during it, so that it also
  /// shows what is on the back.
  void _turn() {
    final t = _sway.value * 2 * math.pi;
    final yaw = _scene == _Scene.discovery ? t : math.sin(t) * 0.45;
    final now = _camera.value;
    // Follows softly, without a jump between the two.
    final turn = (yaw - now.yaw + math.pi) % (2 * math.pi) - math.pi;
    _camera.value = now.copyWith(yaw: now.yaw + turn * 0.06);
  }

  void _follow() {
    if (!mounted) return;
    if (_search.stage case final stage?) _lastStage = stage;
    if (_words.text != _search.words && _search.words.isNotEmpty) {
      _words.text = _search.words;
    }
    setState(() {});
    if (_scene == _Scene.discovery && !_search.isSearching) _reveal();
  }

  List<ShopItem> get _onRing =>
      _search.items.take(DiscoveryLayout.mostThumbs).toList();

  /// Each photo comes up when it is there. One that does not come is not waited
  /// for long.
  Future<void> _loadPhotos(List<ShopItem> items) async {
    if (_scene != _Scene.discovery) return;
    await Future.wait([
      for (final (i, item) in items.take(DiscoveryLayout.mostThumbs).indexed)
        if (shopPhoto(item) case final photo?)
          () async {
            var hasCome = true;
            await precacheImage(
              photo,
              context,
              onError: (_, __) => hasCome = false,
            );
            if (hasCome && mounted && _scene == _Scene.discovery) {
              setState(() => _arrived.add(i));
            }
          }(),
    ]).timeout(const Duration(seconds: 5), onTimeout: () => const []);
    // The last one has just come up. Its thread is sewn in this time.
    if (_arrived.isNotEmpty && mounted && !isStill(context)) {
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }
  }

  Future<void> _begin() async {
    final location = context.read<LocationModel>();
    if (location.place == null) {
      if (await chooseLocation(context) == null || !mounted) return;
    }
    _arrived.clear();
    setState(() => _scene = _Scene.discovery);
    if (!isStill(context)) _sway.repeat();
    unawaited(_search.begin(location.place!));
  }

  void _cancel() {
    setState(() => _scene = _Scene.creation);
    _arrived.clear();
    _search.cancel();
    if (!isStill(context)) _sway.forward(from: 0);
  }

  Future<void> _reveal() async {
    _sway.stop();
    setState(() => _scene = _Scene.change);
    if (isStill(context)) {
      _change.value = 1;
    } else {
      // The gallery has to be laid out once to know where everything goes.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final from = _camera.value;
      void face() => _camera.value = StudioCamera.lerp(
            from,
            const StudioCamera(),
            Curves.easeInOut.transform(math.min(1, _change.value * 1.6)),
          );
      _change.addListener(face);
      await _change.forward(from: 0).orCancel.catchError((_) {});
      _change.removeListener(face);
      if (!mounted) return;
    }
    setState(() => _scene = _Scene.gallery);
  }

  void _skip() => _change.value = 1;

  Future<void> _changePlace() async {
    final old = context.read<LocationModel>().place;
    final place = await chooseLocation(context);
    if (place == null || !mounted || _scene != _Scene.gallery) return;
    // The shops only look at the country.
    if (place.countryCode == old?.countryCode) return;
    await _search.changeCountry(place);
  }

  Future<void> _changeFilters() async {
    FocusScope.of(context).unfocus();
    final place = context.read<LocationModel>().place!;
    final filters = await chooseShopFilters(
      context,
      filters: _search.filters,
      start: _search.start,
      place: place,
      sellers: _search.sellers.toList()..sort(),
      color: _search.color,
    );
    if (filters != null && mounted) await _search.changeFilters(filters, place);
  }

  void _find() {
    FocusScope.of(context).unfocus();
    _search
      ..words = _words.text
      ..find(context.read<LocationModel>().place!);
  }

  /// Without the comparison, for who wants to look through everything.
  void _byWords() => _search.changeFilters(
        _search.filters.copyWith(comparesPicture: false),
        context.read<LocationModel>().place!,
      );

  void _alsoUnconfirmed() => _search.changeFilters(
        _search.filters.copyWith(shipsHere: false),
        context.read<LocationModel>().place!,
      );

  @override
  Widget build(BuildContext context) {
    final place = context.watch<LocationModel>().place;
    final isDark = _scene.index < _Scene.change.index;
    return PopScope(
      canPop: _scene != _Scene.discovery,
      onPopInvokedWithResult: (hasPopped, _) {
        if (!hasPopped) _cancel();
      },
      child: AnnotatedRegion(
        value: isDark || AppConfig.isPreview
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: isDark ? JourneyBackdrop.shade : AppColors.page,
          body: LayoutBuilder(
            builder: (context, constraints) => ListenableBuilder(
              listenable: _change,
              builder: (context, _) => Stack(
                key: _pageKey,
                fit: StackFit.expand,
                children: [
                  JourneyBackdrop(
                    light: Curves.easeInOut.transform(
                      (_change.value * 1.5).clamp(0, 1),
                    ),
                  ),
                  if (!isDark) _gallery(place!),
                  if (_scene != _Scene.gallery)
                    ..._studio(constraints.biggest, place),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // The dark part.

  List<Widget> _studio(Size size, UserPlace? place) {
    final layout = DiscoveryLayout(size);
    final t = _change.value;
    final isIntro = _scene == _Scene.creation;
    final travel =
        const Interval(0.25, 0.85, curve: Curves.easeInOutCubic).transform(t);
    // Before the search there is no ring, and room for a larger design.
    final large = Rect.fromLTRB(
      24,
      70,
      size.width - 24,
      math.max(220, size.height - 300),
    );
    final design = isIntro ? large : layout.design;
    final goal = _rectOf(_designKey);
    return [
      if (!isIntro)
        DiscoveryScene(
          layout: layout,
          stage: _search.stage ?? _lastStage,
          found: _search.stage == null || _search.stage == SearchStage.receiving
              ? _onRing
              : const [],
          arrived: _arrived,
          opacity: (1 - t * 4).clamp(0, 1),
        ),
      AnimatedPositioned.fromRect(
        rect: design,
        duration: Duration(milliseconds: isStill(context) ? 0 : 800),
        curve: Curves.easeInOutCubic,
        child: Transform(
          transform: goal == null
              ? Matrix4.identity()
              : _towards(layout.design, goal, travel),
          child: Opacity(
            opacity: goal == null ? (1 - t * 2).clamp(0, 1) : 1,
            child: DesignStage(
              design: widget.design,
              camera: _camera,
              onTurn: isIntro ? _sway.stop : null,
            ),
          ),
        ),
      ),
      if (_scene == _Scene.change)
        for (final i in _arrived)
          if (_rectOf(_photoKeys[i]) case final goal?)
            _flying(i, layout.thumbOf(i, _onRing.length), goal, t),
      SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(Gaps.l),
              child: switch (_scene) {
                _Scene.creation => _scrolling(size, _introText(place)),
                _Scene.discovery => _scrolling(size, _progress(place!)),
                _ => Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      TextButton(
                        onPressed: _skip,
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
              },
            ),
          ),
        ),
      ),
      if (isIntro)
        const SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: EdgeInsets.all(6),
              child: JourneyBack(),
            ),
          ),
        ),
    ];
  }

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    final page = _pageKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || page is! RenderBox) return null;
    return box.localToGlobal(Offset.zero, ancestor: page) & box.size;
  }

  static Matrix4 _towards(Rect from, Rect to, double t) {
    final rect = Rect.lerp(from, to, t)!;
    final scale = math.min(
      rect.width / from.width,
      rect.height / from.height,
    );
    return Matrix4.identity()
      ..translateByDouble(
        rect.center.dx - from.left - from.width * scale / 2,
        rect.center.dy - from.top - from.height * scale / 2,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Widget _flying(int i, Rect from, Rect goal, double t) {
    // One after the other.
    final start = 0.2 + i * 0.05;
    final along = Interval(start, start + 0.45, curve: Curves.easeInOutCubic)
        .transform(t);
    return Positioned.fromRect(
      rect: Rect.lerp(from, goal, along)!,
      child: IgnorePointer(
        child: FoundThumb(item: _onRing[i], radius: 16 + 4 * along),
      ),
    );
  }

  /// Leaves room for the design when the text is large.
  static Widget _scrolling(Size size, Widget child) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: size.height * 0.6),
        child: SingleChildScrollView(reverse: true, child: child),
      );

  Widget _introText(UserPlace? place) {
    if (!_search.shops.isSetUp) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Gaps.m,
        children: [
          Text(
            'Searching shops is not set up in this version of the app.',
            textAlign: TextAlign.center,
            style: JourneyText.body,
          ),
          Material(
            color: AppColors.page,
            borderRadius: BorderRadius.all(Radius.circular(22)),
            child: Padding(
              padding: EdgeInsets.all(Gaps.m),
              child: _Elsewhere(),
            ),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Your creativity deserves to be out in the world.',
          textAlign: TextAlign.center,
          style: JourneyText.headline,
        ),
        const SizedBox(height: Gaps.m),
        JourneyButton(
          label: place == null ? 'Choose where you live' : 'Find products',
          icon: Icons.arrow_forward_rounded,
          onPressed: _begin,
        ),
        if (place != null)
          JourneyLink(
            label: place.label,
            icon: Icons.place_outlined,
            onPressed: _changePlace,
          )
        else
          const SizedBox(height: Gaps.s),
        const Text(
          'The picture of your design and your country are sent to the search. '
          'Your city stays on your device.',
          textAlign: TextAlign.center,
          style: JourneyText.small,
        ),
      ],
    );
  }

  Widget _progress(UserPlace place) {
    final stage = _search.stage ?? _lastStage;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Text(
              stageText(stage, _search, place.countryName),
              key: ValueKey(stage),
              textAlign: TextAlign.center,
              style: JourneyText.headline.copyWith(fontSize: 23),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Keeps its height, so that the line above stays where it is.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 28),
          child: stage == SearchStage.preparing
              ? const SizedBox.shrink()
              : Understood(
                  colors: [for (final ink in _search.inks) ink.color],
                  graphic: [
                    _search.look?.style ?? '',
                    _search.look?.subject ?? '',
                  ].where((words) => words.isNotEmpty).join(' '),
                ),
        ),
        const SizedBox(height: Gaps.s),
        JourneyLink(label: 'Cancel', onPressed: _cancel),
      ],
    );
  }

  // The light part.

  Widget _gallery(UserPlace place) {
    final t = _change.value;
    final isDone = _scene == _Scene.gallery;
    final text = const Interval(0.35, 0.65).transform(t);
    final rest = const Interval(0.75, 1).transform(t);
    final items = _search.items;
    return IgnorePointer(
      ignoring: !isDone,
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: WideContent(child: _header(place, text, rest)),
            ),
            SliverOpacity(opacity: rest, sliver: _grid(place, items)),
            SliverToBoxAdapter(
              child: Opacity(
                opacity: rest,
                child: WideContent(
                  child: Column(
                    children: [
                      _status(place, items),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: Gaps.l),
                        child: _Elsewhere(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(UserPlace place, double text, double rest) {
    final (title, note) = _search.problem != null && _search.items.isEmpty
        ? ('The search stopped.', 'Your design is safe. Try it again below.')
        : _search.items.isNotEmpty || _search.isSearching
            ? (
                'From imagination to reality.',
                'Here are real products inspired by your creation.'
              )
            : ('One of a kind.', 'That makes your creation rather special.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(
          opacity: rest,
          child: const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: AppBackButton(),
            ),
          ),
        ),
        Row(
          spacing: Gaps.m,
          children: [
            Expanded(
              child: Opacity(
                opacity: text,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: AppTextStyles.headline,
                      ),
                    ),
                    const SizedBox(height: Gaps.s),
                    Text(
                      note,
                      style: AppTextStyles.small.copyWith(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              key: _designKey,
              width: 104,
              height: 124,
              child: _scene == _Scene.gallery
                  ? Image.memory(
                      widget.design.image,
                      semanticLabel: 'Your design',
                    )
                  : null,
            ),
          ],
        ),
        const SizedBox(height: Gaps.m),
        Opacity(opacity: rest, child: _tools(place)),
      ],
    );
  }

  Widget _tools(UserPlace place) {
    final changes = _search.filters.changesFrom(_search.start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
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
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _changePlace,
                  icon: const Icon(Icons.place_outlined, size: 19),
                  label: Text(
                    place.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _changeFilters,
              icon: const Icon(Icons.tune_rounded, size: 19),
              label: Text(changes == 0 ? 'Filters' : 'Filters ($changes)'),
            ),
          ],
        ),
        const SizedBox(height: Gaps.s),
      ],
    );
  }

  /// The closest one large, and the others next to each other.
  Widget _grid(UserPlace place, List<ShopItem> items) => SliverLayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
                constraints.crossAxisExtent,
                WideContent.maxWidth,
              ) -
              Gaps.m * 2;
          final side = (constraints.crossAxisExtent - width) / 2;
          final isLarge = MediaQuery.textScalerOf(context).scale(1) > 1.5;
          final isWide = width > 700;
          const gap = Gaps.m;
          final columns = isLarge ? 1 : math.max(2, width ~/ 230);
          final cell = (width - gap * (columns - 1)) / columns;
          final height = ShopItemCard.heightFor(context, cell);
          Widget card(int i, {bool isLead = false}) => ShopItemCard(
                item: items[i],
                match: _search.matchOf(items[i]),
                isLead: isLead,
                photoRatio: isLead && !isWide ? 0.9 : null,
                photoKey: i < _photoKeys.length ? _photoKeys[i] : null,
                countryName: place.countryName,
                onOpen: () => openSite(
                  context,
                  items[i].url,
                  items[i].seller ?? 'the shop',
                ),
              );
          // On wide pages four small ones stand beside the large one.
          final beside = isWide ? math.min(4, items.length - 1) : 0;
          final inLead = items.isEmpty ? 0 : 1 + beside;
          return SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: side),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (items.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: gap),
                      child: SizedBox(
                        height: isWide ? height * 2 + gap : null,
                        child: Row(
                          spacing: gap,
                          children: [
                            Expanded(child: card(0, isLead: true)),
                            if (beside > 0)
                              SizedBox(
                                width: cell * 2 + gap,
                                child: GridView.count(
                                  physics: const NeverScrollableScrollPhysics(),
                                  padding: EdgeInsets.zero,
                                  crossAxisCount: 2,
                                  crossAxisSpacing: gap,
                                  mainAxisSpacing: gap,
                                  childAspectRatio: cell / height,
                                  children: [
                                    for (var i = 1; i <= beside; i++) card(i),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: gap,
                    mainAxisSpacing: gap,
                    mainAxisExtent: height,
                  ),
                  itemCount: items.length - inLead,
                  itemBuilder: (_, i) => card(i + inLead),
                ),
              ],
            ),
          );
        },
      );

  /// Where the products are from, and how they got their order.
  Widget _about(ShopPage page) {
    final time = TimeOfDay.fromDateTime(page.checkedAt.toLocal());
    String named(bool hasFailed) => page.sources
        .where((source) => source.hasFailed == hasFailed)
        .map((source) => source.name)
        .join(', ');
    final failed = named(true);
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.m),
      child: Text(
        '${_search.compared == 0 ? 'Found by words only. The photos were not '
            'compared with your design. From ${named(false)}.' : 'Compared '
            '${_search.compared} product photos with your design and left out '
            'what does not look like it. From ${named(false)}, closest match '
            'first.'} Prices checked at '
        '${time.format(context)}.'
        '${failed.isEmpty ? '' : ' $failed did not answer.'}'
        '${_search.items.any((item) => item.isSponsored) ? '' : ' No paid places.'}',
        textAlign: TextAlign.center,
        style: AppTextStyles.small,
      ),
    );
  }

  Widget _status(UserPlace place, List<ShopItem> shown) {
    if (_search.problem case final problem?) {
      return PageNote(
        text: problem,
        action: 'Try again',
        onAction: () => _search.last == null
            ? _search.find(place)
            : _search.findMore(place),
      );
    }
    if (_search.stage case final stage?) {
      return Padding(
        padding: const EdgeInsets.all(Gaps.l),
        child: Column(
          spacing: Gaps.m,
          children: [
            const SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            Text(
              stageText(stage, _search, place.countryName),
              textAlign: TextAlign.center,
              style: AppTextStyles.small,
            ),
          ],
        ),
      );
    }
    final filters = _search.filters;
    if (shown.isEmpty && _search.compared > 0 && filters.sellers.isEmpty) {
      final (action, act) = !_search.isBroad || filters.product != null
          ? ('Broaden the search', () => _search.broaden(place))
          : _search.hasMore
              ? ('Look further', () => _search.findMore(place))
              : ('Search by words only', _byWords);
      return PageNote(
        text: "We couldn't find strong visual matches right now.",
        action: action,
        onAction: act,
      );
    }
    if (shown.isEmpty && filters.sellers.isEmpty && filters.shipsHere) {
      return PageNote(
        text: 'No shop confirmed that it delivers something like this to '
            '${place.countryName}. Try other words, or also look at shops '
            'that did not confirm it.',
        action: 'Show those too',
        onAction: _alsoUnconfirmed,
      );
    }
    if (shown.isEmpty && !_search.hasMore) {
      return const PageNote(
        text: 'Nothing like this was found. Try fewer or other words, or '
            'change the filters.',
      );
    }
    return Column(
      children: [
        if (_search.hasLooser)
          PageNote(
            text:
                'These are the ones that really look like your design. Others '
                'only have something in common with it.',
            action: 'Show looser matches',
            onAction: () => _search.broaden(place),
          )
        else if (_search.hasMore)
          PageNote(
            text: shown.isEmpty ? 'Nothing on this page of the results.' : null,
            action: 'Look further',
            onAction: () => _search.findMore(place),
          ),
        if (_search.last case final page? when shown.isNotEmpty) _about(page),
      ],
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
