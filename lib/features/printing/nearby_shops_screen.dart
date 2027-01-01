import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/printing/print_shop_screen.dart';
import 'package:custom_craft/features/printing/shop_list.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/page_note.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/material.dart';

/// Every print shop of the country that is only known from the map. Nobody has
/// checked what they print on.
class NearbyShopsScreen extends StatefulWidget implements WidePage {
  const NearbyShopsScreen({
    super.key,
    required this.found,
    required this.latitude,
    required this.longitude,
    required this.from,
    required this.design,
  });

  final FoundShops found;
  final double latitude;
  final double longitude;

  /// Where distances are measured from, in words.
  final String from;
  final DesignSubject design;

  @override
  State<NearbyShopsScreen> createState() => _NearbyShopsScreenState();
}

class _NearbyShopsScreenState extends State<NearbyShopsScreen> {
  static const _distances = [5.0, 10.0, 25.0, 50.0, double.infinity];

  late final _shops = [
    for (final shop in widget.found.shops)
      if (shop.facts == null) shop,
  ];
  late final _methods = {for (final shop in _shops) ...shop.methods}.toList()
    ..sort((a, b) => a.index.compareTo(b.index));
  final _name = TextEditingController();
  double _radius = nearbyRadius;
  PrintMethod? _method;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<NearbyShop> get _found {
    final words = _name.text.trim().toLowerCase();
    return [
      for (final near in shopsNear(
        _shops,
        widget.latitude,
        widget.longitude,
        radius: _radius,
      ))
        if ((_method == null || near.shop.methods.contains(_method)) &&
            (words.isEmpty ||
                near.shop.name.toLowerCase().contains(words) ||
                (near.shop.address ?? '').toLowerCase().contains(words)))
          near,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final clothes = found.where((one) => one.shop.clothes != null).toList();
    final others = found.where((one) => one.shop.clothes == null).toList();
    return Scaffold(
      appBar: const PageAppBar(
        title: 'Print shops on the map',
        leading: AppBackButton(),
      ),
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            _row(_filters()),
            if (found.isEmpty)
              _row(
                PageNote(
                  text: 'No print shop like this is known here.',
                  action: _radius.isFinite ? 'Look in the whole country' : null,
                  onAction: () => setState(() => _radius = double.infinity),
                ),
              ),
            if (clothes.isNotEmpty) ...[
              _title(
                'May print on clothes',
                'Their name or the map says so. Ask before you order.',
              ),
              _list(clothes),
            ],
            if (others.isNotEmpty) ...[
              _title(
                'Other print shops',
                'It is not known what they print on. Ask first.',
              ),
              _list(others),
            ],
            _row(ShopSources(sources: widget.found.sources)),
          ],
        ),
      ),
    );
  }

  static Widget _row(Widget child) =>
      SliverToBoxAdapter(child: _Column(child: child));

  Widget _title(String title, String note) => _row(
        Padding(
          padding: const EdgeInsets.only(top: Gaps.l, bottom: Gaps.m),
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

  Widget _list(List<NearbyShop> shops) => SliverList.builder(
        itemCount: shops.length,
        itemBuilder: (context, i) => _Column(
          child: ShopRow(
            near: shops[i],
            onOpen: () => openPage<void>(
              context,
              PrintShopScreen(
                near: shops[i],
                from: widget.from,
                design: widget.design,
              ),
            ),
          ),
        ),
      );

  Widget _filters() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gaps.s,
        children: [
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.card,
              hintText: 'Search a name or street',
              prefixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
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
          if (_methods.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: Gaps.s,
                children: [
                  for (final method in [null, ..._methods])
                    ChoiceChip(
                      label: Text(method?.label ?? 'Any way of printing'),
                      selected: method == _method,
                      onSelected: (_) => setState(() => _method = method),
                    ),
                ],
              ),
            ),
        ],
      );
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
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: child,
          ),
        ),
      );
}
