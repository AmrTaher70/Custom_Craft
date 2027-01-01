import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/location/location_sheet.dart';
import 'package:custom_craft/features/location/place_button.dart';
import 'package:custom_craft/features/printing/print_advice.dart';
import 'package:custom_craft/features/printing/print_advice_sheet.dart';
import 'package:custom_craft/features/printing/print_shop_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:custom_craft/widgets/page_note.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:custom_craft/widgets/site_row.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _chatShops = <Site>[
  (
    name: 'Print Let',
    logo: AssetsData.printLegLogo,
    url: 'https://www.instagram.com/direct/t/102436881156532?hl=en',
    isLogoWhite: false,
  ),
  (
    name: 'Print T-shirt',
    logo: AssetsData.printTshirtLogo,
    url: 'https://www.instagram.com/direct/t/102753431123691',
    isLogoWhite: false,
  ),
  (
    name: 'Design Kaf',
    logo: AssetsData.kafLogo,
    url: 'https://www.instagram.com/direct/t/102984774433894?hl=en',
    isLogoWhite: false,
  ),
];

/// Businesses near the user that may print a finished design. Orders are made
/// with them directly.
class PrintShopsScreen extends StatefulWidget implements WidePage {
  const PrintShopsScreen({super.key, required this.design});

  final DesignSubject design;

  @override
  State<PrintShopsScreen> createState() => _PrintShopsScreenState();
}

class _PrintShopsScreenState extends State<PrintShopsScreen> {
  static const _distances = [5.0, 10.0, 25.0, 50.0, double.infinity];

  late final _source = context.read<PrintShopSource>();
  final _name = TextEditingController();
  double _radius = 25;
  PrintMethod? _method;

  /// The country that [_shops] are in.
  String? _country;
  List<PrintShop>? _shops;
  bool _isLoading = false;
  bool _hasFailed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final country = context.watch<LocationModel>().place?.countryCode;
    if (country != null && country != _country) _load(country);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load(String country) async {
    _country = country;
    _isLoading = true;
    _hasFailed = false;
    List<PrintShop>? shops;
    try {
      shops = await _source.shopsIn(country);
    } catch (error) {
      debugPrint('Could not load the print shops: $error');
      if (mounted && country == _country) setState(() => _hasFailed = true);
    }
    if (!mounted || country != _country) return;
    setState(() {
      _shops = shops;
      _isLoading = false;
      _method = null;
    });
  }

  List<NearbyShop> _found(double latitude, double longitude) {
    final words = _name.text.trim().toLowerCase();
    return [
      for (final near
          in shopsNear(_shops!, latitude, longitude, radius: _radius))
        if ((_method == null || near.shop.methods.contains(_method)) &&
            (words.isEmpty ||
                near.shop.name.toLowerCase().contains(words) ||
                (near.shop.address ?? '').toLowerCase().contains(words)))
          near,
    ];
  }

  void _open(NearbyShop near, String from) => openPage<void>(
        context,
        PrintShopScreen(near: near, from: from, design: widget.design),
      );

  @override
  Widget build(BuildContext context) {
    final location = context.watch<LocationModel>();
    final place = location.place;
    return Scaffold(
      appBar: const PageAppBar(
        title: 'Printing services',
        leading: AppBackButton(),
      ),
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            _row(_Head(design: widget.design)),
            if (place == null)
              _row(
                PageNote(
                  text: 'Choose your city to see print shops around it.',
                  action: 'Choose your city',
                  onAction: () => chooseLocation(context),
                ),
              )
            else
              ..._results(place, location.position),
          ],
        ),
      ),
    );
  }

  /// Something at the width of this page's list.
  static Widget _row(Widget child) =>
      SliverToBoxAdapter(child: _Column(child: child));

  List<Widget> _results(UserPlace place, (double, double)? position) {
    final filters = _row(_filters(place));
    final at = position ??
        (place.latitude == null ? null : (place.latitude!, place.longitude!));
    if (_isLoading) {
      return [
        filters,
        _row(
          const Padding(
            padding: EdgeInsets.all(Gaps.xl),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    if (_hasFailed) {
      return [
        filters,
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
    if (_shops == null) {
      return [
        filters,
        _row(
          PageNote(
            text: 'There is no list of print shops for ${place.countryName} '
                'yet. The shops above answer on Instagram.',
          ),
        ),
      ];
    }
    if (at == null) {
      return [
        filters,
        _row(
          PageNote(
            text: 'It is not known where ${place.city} is. Choose a larger '
                'city close to it from the list.',
            action: 'Choose another city',
            onAction: () => chooseLocation(context),
          ),
        ),
      ];
    }
    final found = _found(at.$1, at.$2);
    final from = position == null ? 'the middle of ${place.city}' : 'you';
    final forClothes = found.where((near) => near.shop.isForClothes).toList();
    final others = found.where((near) => !near.shop.isForClothes).toList();
    return [
      filters,
      if (found.isEmpty)
        _row(
          PageNote(
            text: 'No print shop like this is known here.',
            action: _radius.isFinite ? 'Look in the whole country' : null,
            onAction: () => setState(() => _radius = double.infinity),
          ),
        ),
      if (forClothes.isNotEmpty) ...[
        _title(
          'May print on clothes',
          'Their name or a public map says so. Ask before you order.',
        ),
        _list(forClothes, from),
      ],
      if (others.isNotEmpty) ...[
        _title(
          'Other print shops',
          'It is not known what they print on. Ask first.',
        ),
        _list(others, from),
      ],
      _row(_Credit(source: _source)),
    ];
  }

  Widget _title(String title, String note) => _row(
        Padding(
          padding: const EdgeInsets.only(top: Gaps.m, bottom: Gaps.s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: AppTextStyles.sectionTitle),
              ),
              Text(note, style: AppTextStyles.small),
            ],
          ),
        ),
      );

  Widget _list(List<NearbyShop> shops, String from) => SliverList.builder(
        itemCount: shops.length,
        itemBuilder: (_, i) => _Column(
          child: Padding(
            padding: const EdgeInsets.only(bottom: Gaps.s),
            child: _ShopCard(
              near: shops[i],
              onTap: () => _open(shops[i], from),
            ),
          ),
        ),
      );

  Widget _filters(UserPlace place) {
    final methods = {
      for (final shop in _shops ?? const <PrintShop>[]) ...shop.methods,
    }.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gaps.s,
      children: [
        PlaceButton(place: place, onTap: () => chooseLocation(context)),
        if (_shops != null) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: Gaps.s,
              children: [
                for (final distance in _distances)
                  ChoiceChip(
                    label: Text(
                      distance.isFinite
                          ? '${distance.round()} km'
                          : 'Whole country',
                    ),
                    selected: distance == _radius,
                    onSelected: (_) => setState(() => _radius = distance),
                  ),
              ],
            ),
          ),
          if (methods.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: Gaps.s,
                children: [
                  for (final method in [null, ...methods])
                    ChoiceChip(
                      label: Text(method?.label ?? 'Any way of printing'),
                      selected: method == _method,
                      onSelected: (_) => setState(() => _method = method),
                    ),
                ],
              ),
            ),
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.card,
              hintText: 'Search a name or street',
              prefixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The page is a list, so it stays narrow on wide screens.
class _Column extends StatelessWidget {
  const _Column({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
            child: child,
          ),
        ),
      );
}

/// Advice for the design, and shops that are a chat away.
class _Head extends StatelessWidget {
  const _Head({required this.design});

  final DesignSubject design;

  @override
  Widget build(BuildContext context) {
    final (document, product) = (design.document, design.product);
    final best = document == null || product == null
        ? null
        : adviseOn(document, product, Amount.few).first;
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.s, bottom: Gaps.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (best != null) ...[
            AppCard(
              onTap: () => showPrintAdvice(context, document!, product!),
              child: Padding(
                padding: const EdgeInsets.all(Gaps.m),
                child: Row(
                  spacing: Gaps.m,
                  children: [
                    const Icon(
                      Icons.lightbulb_outline_rounded,
                      color: AppColors.primary,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${best.method.label} may suit your design',
                            style: AppTextStyles.label,
                          ),
                          const Text(
                            'Compare the ways of printing',
                            style: AppTextStyles.small,
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.mutedText,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gaps.m),
          ],
          const Text('Chat with a shop on Instagram',
              style: AppTextStyles.label),
          const SizedBox(height: Gaps.s),
          const SiteRow(sites: _chatShops),
        ],
      ),
    );
  }
}

/// How far away something is, in words.
String distanceLabel(double kilometres) => kilometres < 1
    ? 'less than 1 km'
    : kilometres < 10
        ? '${kilometres.toStringAsFixed(1)} km'
        : '${kilometres.round()} km';

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.near, required this.onTap});

  final NearbyShop near;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shop = near.shop;
    final methods = shop.methods.map((method) => method.label).join(', ');
    return AppCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gaps.s,
              children: [
                Expanded(
                  child: Text(
                    shop.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label,
                  ),
                ),
                Text(
                  shop.isRough
                      ? 'Place not exact'
                      : distanceLabel(near.kilometres),
                  style: AppTextStyles.small.copyWith(color: AppColors.primary),
                ),
              ],
            ),
            if (shop.address case final address?)
              Text(
                address,
                textDirection: TextFonts.directionOf(address),
                textAlign: TextAlign.left,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.small,
              ),
            if (methods.isNotEmpty)
              Text(
                shop.confirmed == null
                    ? 'Name mentions $methods'
                    : 'Confirmed: $methods',
                style: AppTextStyles.small.copyWith(color: AppColors.primary),
              ),
          ],
        ),
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.source});

  final PrintShopSource source;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gaps.m),
      child: Column(
        children: [
          const Text(
            'Shops come from public maps and were not checked by us.',
            textAlign: TextAlign.center,
            style: AppTextStyles.small,
          ),
          TextButton(
            onPressed: () => openSite(context, source.creditUrl, 'the page'),
            child: Text(
              source.credit,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
