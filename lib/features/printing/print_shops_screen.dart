import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/journey/design_stage.dart';
import 'package:custom_craft/features/journey/journey_backdrop.dart';
import 'package:custom_craft/features/journey/thread_painter.dart';
import 'package:custom_craft/features/location/location_sheet.dart';
import 'package:custom_craft/features/printing/method_picture.dart';
import 'package:custom_craft/features/printing/nearby_shops_screen.dart';
import 'package:custom_craft/features/printing/prepared_print.dart';
import 'package:custom_craft/features/printing/print_advice.dart';
import 'package:custom_craft/features/printing/print_files_screen.dart';
import 'package:custom_craft/features/printing/print_shop_screen.dart';
import 'package:custom_craft/features/printing/shop_list.dart';
import 'package:custom_craft/features/printing/shops_around.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/print_files.dart';
import 'package:custom_craft/widgets/page_note.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// From a finished design to somebody who can print it: what is printed, in
/// which way, and by whom. Orders are made with the shops directly.
class PrintShopsScreen extends StatefulWidget implements WidePage {
  const PrintShopsScreen({super.key, required this.design});

  final DesignSubject design;

  @override
  State<PrintShopsScreen> createState() => _PrintShopsScreenState();
}

class _PrintShopsScreenState extends State<PrintShopsScreen>
    with TickerProviderStateMixin {
  /// The product fills the page at 0, and is the head of the page at 1.
  late final _arrival = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  final _camera = ValueNotifier(StudioCamera.entrance);
  StudioCamera _from = StudioCamera.entrance;
  StudioCamera _to = _whole;

  /// The view goes behind the words at the bottom, so the product stands a
  /// little higher than its middle.
  static const _whole = StudioCamera(zoom: 0.84, pan: Offset(0, -0.1));

  final _isModelReady = Completer<void>();

  /// A slow device does not hold anybody up.
  Timer? _patience;
  bool _isIntro = true;

  PreparedPrint? _print;

  /// The artwork of each area.
  List<ui.Image> _pictures = const [];

  /// The area that is looked at. Null for the whole product.
  int? _area;

  Amount _amount = Amount.few;
  PrintMethod? _method;
  bool _isAround = false;

  late final _directory = context.read<PrintShopDirectory>();
  String? _country;
  FoundShops? _found;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    _move.addListener(() {
      _camera.value = StudioCamera.lerp(
        _from,
        _to,
        Curves.easeInOutCubic.transform(_move.value),
      );
    });
    _choose(_amount);
    if (widget.design.document != null) _prepare();
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Without movement or a model there is nothing to tour.
    if (_isIntro && (isStill(context) || widget.design.document == null)) {
      _isIntro = false;
      _camera.value = _whole;
      _arrival.value = 1;
    }
    final country = context.watch<LocationModel>().place?.countryCode;
    if (country != null && country != _country) _load(country);
  }

  @override
  void dispose() {
    _patience?.cancel();
    _arrival.dispose();
    _move.dispose();
    _camera.dispose();
    for (final picture in _pictures) {
      picture.dispose();
    }
    super.dispose();
  }

  Future<void> _prepare() async {
    final pictures = <ui.Image>[];
    try {
      final print = await PreparedPrint.of(widget.design);
      for (final area in print.files.areas) {
        final Rect(:width, :longestSide) = area.bounds;
        pictures.add(await print.files.draw(area, 640 * width / longestSide));
      }
      if (mounted) {
        setState(() {
          _print = print;
          _pictures = pictures;
        });
        return;
      }
    } catch (error) {
      // The page works without them, only with less to see.
      debugPrint('Could not prepare the artwork: $error');
    }
    for (final picture in pictures) {
      picture.dispose();
    }
  }

  Future<void> _load(String country) async {
    _country = country;
    _found = null;
    _hasFailed = false;
    FoundShops? found;
    try {
      found = await _directory.shopsIn(country);
    } catch (error) {
      debugPrint('Could not load the print shops: $error');
    }
    if (!mounted || country != _country) return;
    setState(() {
      _found = found;
      _hasFailed = found == null;
    });
  }

  // The camera.

  Future<void> _lookFrom(StudioCamera to) async {
    if (isStill(context)) {
      _camera.value = to;
      return;
    }
    _from = _camera.value;
    _to = to;
    await _move.forward(from: 0).orCancel.catchError((_) {});
  }

  /// Goes round the printed places once, and then to the page.
  Future<void> _play() async {
    if (!mounted || !_isIntro) return;
    _patience = Timer(const Duration(seconds: 7), _modelIsReady);
    await _isModelReady.future;
    if (!mounted || !_isIntro) return;
    await _lookFrom(_whole);
    final areas = _print?.files.areas ?? const [];
    for (var i = 0; i < math.min(3, areas.length); i++) {
      if (!mounted || !_isIntro) return;
      setState(() => _area = i);
      await _lookFrom(_print!.cameraOn(areas[i]));
      await Future<void>.delayed(const Duration(milliseconds: 550));
    }
    if (mounted && _isIntro) await _arrive();
  }

  void _modelIsReady() {
    _patience?.cancel();
    if (!_isModelReady.isCompleted) _isModelReady.complete();
  }

  Future<void> _arrive() async {
    if (!_isIntro) return;
    _patience?.cancel();
    setState(() {
      _isIntro = false;
      _area = null;
    });
    unawaited(_lookFrom(_whole));
    await _arrival.forward().orCancel.catchError((_) {});
  }

  void _lookAt(int? area) {
    setState(() => _area = area);
    _lookFrom(
      area == null ? _whole : _print!.cameraOn(_print!.files.areas[area]),
    );
  }

  // What is chosen.

  List<PrintAdvice> get _advice {
    final DesignSubject(:document, :product) = widget.design;
    if (document == null || product == null) return const [];
    return [
      for (final one in adviseOn(document, product, _amount))
        if (one.fit != Fit.poor) one,
    ];
  }

  void _choose(Amount amount) {
    _amount = amount;
    final advice = _advice;
    if (!advice.any((one) => one.method == _method)) {
      _method = advice.firstOrNull?.method;
    }
  }

  int get _pieces => switch (_amount) {
        Amount.few => 1,
        Amount.some => 11,
        Amount.many => 51,
      };

  void _open(NearbyShop near, String from) => openPage<void>(
        context,
        PrintShopScreen(near: near, from: from, design: widget.design),
      );

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: AppColors.page,
          body: LayoutBuilder(
            builder: (_, page) {
              final isWide = page.maxWidth > 860;
              return ListenableBuilder(
                listenable: _arrival,
                builder: (_, __) {
                  final t = Curves.easeInOutCubic.transform(_arrival.value);
                  final head = isWide
                      ? Size(page.maxWidth * 0.46, page.maxHeight)
                      : Size(
                          page.maxWidth,
                          math.min(page.maxHeight * 0.5, 430),
                        );
                  final stage = Size.lerp(page.biggest, head, t)!;
                  return isWide
                      ? Stack(
                          children: [
                            if (!_isIntro)
                              Positioned.fill(
                                left: head.width,
                                child: Opacity(
                                  opacity: t,
                                  child: _page(null),
                                ),
                              ),
                            Positioned.fromRect(
                              rect: Offset.zero & stage,
                              child: _stage(t),
                            ),
                          ],
                        )
                      : _page(
                          SizedBox.fromSize(size: stage, child: _stage(t)),
                          page.biggest,
                        );
                },
              );
            },
          ),
        ),
      );

  // The product.

  Widget _stage(double t) {
    final areas = _print?.files.areas ?? const <PrintArea>[];
    final area = _area;
    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(28 * t)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _isIntro ? _arrive : null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const JourneyBackdrop(),
            DesignStage(
              pictureInsets: EdgeInsets.fromLTRB(
                16,
                56,
                16,
                ui.lerpDouble(250, 66, t)!,
              ),
              design: widget.design,
              camera: _camera,
              onReady: _modelIsReady,
              onTurn: _isIntro
                  ? null
                  : () {
                      _move.stop();
                      if (_area != null) setState(() => _area = null);
                    },
            ),
            // Keeps the words readable in front of any product.
            Align(
              alignment: Alignment.bottomCenter,
              child: IgnorePointer(
                child: Container(
                  height: ui.lerpDouble(380, 110, t),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x0012313A), JourneyBackdrop.shade],
                      stops: [0, 0.55],
                    ),
                  ),
                ),
              ),
            ),
            if (_isIntro)
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The artwork that the camera looks at, off the cloth.
                        SizedBox(
                          height: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.5)
                              .scale(128),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 420),
                            switchInCurve: Curves.easeOutCubic,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween(
                                  begin: const Offset(0, -0.5),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            ),
                            child: area == null
                                ? const Text(
                                    'Make your design real.',
                                    key: ValueKey('title'),
                                    textAlign: TextAlign.center,
                                    style: JourneyText.headline,
                                  )
                                : _Lifted(
                                    key: ValueKey(area),
                                    picture: _pictures[area],
                                    cloth: widget.design.document!.color,
                                    label: areas[area].label,
                                  ),
                          ),
                        ),
                        const SizedBox(height: Gaps.s),
                        const Text(
                          'Find the right people to bring your creation to '
                          'life.',
                          textAlign: TextAlign.center,
                          style: JourneyText.body,
                        ),
                        JourneyLink(label: 'Skip', onPressed: _arrive),
                      ],
                    ),
                  ),
                ),
              )
            else if (areas.isNotEmpty)
              Align(
                alignment: Alignment.bottomCenter,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Row(
                    children: [
                      for (final (i, label) in [
                        (null, 'Whole'),
                        for (final (i, area) in areas.indexed) (i, area.label),
                      ])
                        _AreaButton(
                          label: label,
                          isChosen: i == area,
                          onTap: () => _lookAt(i),
                        ),
                    ],
                  ),
                ),
              ),
            const SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: EdgeInsets.all(6),
                  child: JourneyBack(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // The page below it, or beside it on wide screens.

  Widget _page(Widget? stage, [Size? size]) {
    final location = context.watch<LocationModel>();
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            physics: _isIntro ? const NeverScrollableScrollPhysics() : null,
            slivers: [
              if (stage != null) SliverToBoxAdapter(child: stage),
              if (!_isIntro) ...[
                if (stage == null)
                  const SliverSafeArea(
                    bottom: false,
                    sliver: SliverToBoxAdapter(child: SizedBox(height: Gaps.l)),
                  ),
                _row(_headline()),
                if (_advice.isNotEmpty) ...[
                  _row(_amounts()),
                  SliverToBoxAdapter(child: _methods()),
                  _row(_reason()),
                ],
                ..._people(location),
              ],
            ],
          ),
        ),
        if (!_isIntro && widget.design.document != null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
                onPressed: () => openPage<void>(
                  context,
                  PrintFilesScreen(design: widget.design),
                ),
                child: const Text('Prepare print files'),
              ),
            ),
          ),
      ],
    );
  }

  static Widget _row(Widget child) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: child,
        ),
      );

  static Widget _heading(String text) => Semantics(
        header: true,
        child: Text(
          text,
          style: AppTextStyles.headline.copyWith(fontSize: 25),
        ),
      );

  Widget _headline() => Padding(
        padding: const EdgeInsets.only(top: Gaps.l, bottom: Gaps.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gaps.s,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Make your design real.',
                style: AppTextStyles.headline.copyWith(fontSize: 34),
              ),
            ),
            Text(
              'Find the right people to bring your creation to life.',
              style: AppTextStyles.small.copyWith(fontSize: 17),
            ),
          ],
        ),
      );

  Widget _amounts() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('How should it be made?'),
          const SizedBox(height: 12),
          Wrap(
            spacing: Gaps.s,
            runSpacing: Gaps.s,
            children: [
              for (final amount in Amount.values)
                ChoiceChip(
                  label: Text('${amount.label} pieces'),
                  selected: amount == _amount,
                  onSelected: (_) => setState(() => _choose(amount)),
                ),
            ],
          ),
          const SizedBox(height: Gaps.m),
        ],
      );

  Widget _methods() {
    final text = MediaQuery.textScalerOf(context);
    final artwork = _pictures.isEmpty ? null : _pictures[_area ?? 0];
    return SizedBox(
      height: 164 + text.scale(28),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final PrintAdvice(:method) in _advice)
            _MethodTile(
              method: method,
              isChosen: method == _method,
              onTap: () => setState(() => _method = method),
              picture: artwork == null
                  ? null
                  : MethodPicture(
                      method: method,
                      artwork: artwork,
                      cloth: widget.design.document!.color,
                      isCloth: widget.design.product!.isCloth,
                    ),
            ),
        ],
      ),
    );
  }

  Widget _reason() {
    final chosen = _advice.where((one) => one.method == _method).firstOrNull;
    if (chosen == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: Gaps.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              '${chosen.method.note}. ${chosen.reason}',
              key: ValueKey(chosen.method),
              style: AppTextStyles.small
                  .copyWith(fontSize: 16, color: AppColors.icon),
            ),
          ),
          Text(
            '${_pictures.isEmpty ? '' : 'The pictures are illustrations, not '
                'proofs. '}The shop decides what works.',
            style: AppTextStyles.small,
          ),
        ],
      ),
    );
  }

  List<Widget> _people(LocationModel location) {
    final place = location.place;
    final product = widget.design.product;
    final what = product?.name.toLowerCase() ?? 'product';
    final title = Padding(
      padding: const EdgeInsets.only(bottom: Gaps.s),
      child: _heading('People who can make it'),
    );
    if (place == null) {
      return [
        _row(title),
        _row(
          PageNote(
            text: 'Say where you are to see who prints near you.',
            action: 'Choose your city',
            onAction: () => chooseLocation(context),
          ),
        ),
      ];
    }
    final placeLine = Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.only(right: Gaps.s),
          minimumSize: const Size(48, 48),
        ),
        onPressed: () => chooseLocation(context),
        icon: const Icon(Icons.place_outlined, size: 20),
        label: Text(
          place.label,
          semanticsLabel: 'Change location, now ${place.label}',
        ),
      ),
    );
    final head = [_row(title), _row(placeLine)];
    if (_hasFailed) {
      return [
        ...head,
        _row(
          PageNote(
            text: 'The print shops could not be loaded.',
            action: 'Try again',
            onAction: () => setState(() {
              _load(place.countryCode);
            }),
          ),
        ),
      ];
    }
    final found = _found;
    if (found == null) {
      return [
        ...head,
        _row(
          const Padding(
            padding: EdgeInsets.all(Gaps.xl),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    if (found.shops.isEmpty) {
      return [
        ...head,
        _row(
          PageNote(
            text: 'No print shops in ${place.countryName} are known yet. Your '
                'print files work with any shop that you find.',
          ),
        ),
      ];
    }
    final position = location.position;
    final at = position ??
        (place.latitude == null ? null : (place.latitude!, place.longitude!));
    final from = position == null ? 'the middle of ${place.city}' : 'you';
    final shops = shopsFor(
      found.shops,
      kind: product == null ? null : printKind(product.id),
      countryCode: place.countryCode,
      latitude: at?.$1,
      longitude: at?.$2,
      method: _method,
      pieces: _pieces,
    );
    final onMap = [
      for (final shop in found.shops)
        if (shop.facts == null) shop,
    ];
    final close = at == null
        ? const <NearbyShop>[]
        : shopsNear(onMap, at.$1, at.$2, radius: nearbyRadius);
    final likely = product?.isCloth ?? true
        ? close.where((one) => one.shop.clothes != null).toList()
        : close;
    final canShowAround = close.any((one) => !one.shop.isRough);
    final kind = product == null ? null : printKind(product.id);
    return [
      ...head,
      if (canShowAround)
        _row(
          Padding(
            padding: const EdgeInsets.only(bottom: Gaps.m),
            child: Wrap(
              spacing: Gaps.s,
              children: [
                for (final isAround in [false, true])
                  ChoiceChip(
                    label: Text(isAround ? 'Around you' : 'List'),
                    selected: isAround == _isAround,
                    onSelected: (_) => setState(() => _isAround = isAround),
                  ),
              ],
            ),
          ),
        ),
      if (_isAround && canShowAround)
        _row(
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ShopsAround(
                shops: [
                  ...shops.where(
                    (one) => !one.shop.isRough && !one.shop.isOnline,
                  ),
                  ...close.where((one) => !one.shop.isRough),
                ],
                latitude: at!.$1,
                longitude: at.$2,
                middle: position == null ? place.city : 'You',
                onOpen: (near) => _open(near, from),
              ),
            ),
          ),
        )
      else ...[
        if (shops.isEmpty)
          _row(
            Padding(
              padding: const EdgeInsets.only(bottom: Gaps.m),
              child: Text(
                'No shop that reaches ${place.countryName} says on its website '
                'that it prints on your $what.'
                '${close.isEmpty ? '' : ' Ask the ones on the map.'}',
                style: AppTextStyles.small.copyWith(fontSize: 16),
              ),
            ),
          )
        else ...[
          _row(
            Padding(
              padding: const EdgeInsets.only(bottom: Gaps.l),
              child: LeadShop(
                near: shops.first,
                kind: kind,
                method: _method,
                onOpen: () => _open(shops.first, from),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: shops.length - 1,
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ShopRow(
                near: shops[i + 1],
                kind: kind,
                method: _method,
                onOpen: () => _open(shops[i + 1], from),
              ),
            ),
          ),
        ],
        if (at != null && onMap.isNotEmpty) ...[
          _row(
            Padding(
              padding: const EdgeInsets.only(top: Gaps.xl, bottom: Gaps.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  _heading('Also near ${place.city}'),
                  const Text(
                    'From a public map. Nobody has checked what they print on, '
                    'so ask first.',
                    style: AppTextStyles.small,
                  ),
                ],
              ),
            ),
          ),
          for (final near in likely.take(3))
            _row(ShopRow(near: near, onOpen: () => _open(near, from))),
          _row(
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => openPage<void>(
                context,
                NearbyShopsScreen(
                  found: found,
                  latitude: at.$1,
                  longitude: at.$2,
                  from: from,
                  design: widget.design,
                ),
              ),
              child: const Text('Search all shops on the map'),
            ),
          ),
        ],
      ],
      _row(ShopSources(sources: found.sources)),
    ];
  }
}

/// A print without its product, in the intro.
class _Lifted extends StatelessWidget {
  const _Lifted({
    super.key,
    required this.picture,
    required this.cloth,
    required this.label,
  });

  final ui.Image picture;
  final Color cloth;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        spacing: 6,
        children: [
          Expanded(
            child: CustomPaint(
              foregroundPainter: _CutLine(),
              child: Container(
                margin: const EdgeInsets.all(5),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cloth,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: RawImage(image: picture),
              ),
            ),
          ),
          Text(label, style: JourneyText.small),
        ],
      );
}

/// Stitches around a piece.
class _CutLine extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => paintSeam(
        canvas,
        Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              (Offset.zero & size).deflate(1),
              const Radius.circular(14),
            ),
          ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..color = AppColors.mint,
      );

  @override
  bool shouldRepaint(_CutLine old) => false;
}

class _AreaButton extends StatelessWidget {
  const _AreaButton({
    required this.label,
    required this.isChosen,
    required this.onTap,
  });

  final String label;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: isChosen,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: isChosen ? AppColors.ink : Colors.white,
            backgroundColor: isChosen ? Colors.white : Colors.transparent,
            minimumSize: const Size(56, 44),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: const StadiumBorder(),
          ),
          child: Text(label),
        ),
      );
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.method,
    required this.isChosen,
    required this.onTap,
    required this.picture,
  });

  final PrintMethod method;
  final bool isChosen;
  final VoidCallback onTap;

  /// Null while it is not there.
  final Widget? picture;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: isChosen,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 148,
                  height: 148,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      width: 2.5,
                      color: isChosen ? AppColors.ink : Colors.transparent,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: picture ?? const ColoredBox(color: AppColors.stage),
                  ),
                ),
                const SizedBox(height: 4),
                Text(method.label, style: AppTextStyles.label),
              ],
            ),
          ),
        ),
      );
}
