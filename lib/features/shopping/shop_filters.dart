import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/ui/tool_sheet.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// How the products in the shops are narrowed down.
@immutable
class ShopFilters {
  const ShopFilters({
    this.product,
    this.comparesPicture = true,
    this.hasSameColor = false,
    this.shipsHere = true,
    this.isLocal = false,
    this.inStock = true,
    this.minPrice,
    this.maxPrice,
    this.sellers = const {},
  });

  /// Null for every kind of product.
  final Product? product;

  /// Whether products have to look like the design. Otherwise the words decide.
  final bool comparesPicture;
  final bool hasSameColor;
  final bool shipsHere;
  final bool isLocal;
  final bool inStock;
  final double? minPrice;
  final double? maxPrice;

  /// Only these shops, or all when it is empty.
  final Set<String> sellers;

  ShopFilters copyWith({
    Product? Function()? product,
    bool? comparesPicture,
    bool? hasSameColor,
    bool? shipsHere,
    bool? isLocal,
    bool? inStock,
    double? Function()? minPrice,
    double? Function()? maxPrice,
    Set<String>? sellers,
  }) =>
      ShopFilters(
        product: product == null ? this.product : product(),
        comparesPicture: comparesPicture ?? this.comparesPicture,
        hasSameColor: hasSameColor ?? this.hasSameColor,
        shipsHere: shipsHere ?? this.shipsHere,
        isLocal: isLocal ?? this.isLocal,
        inStock: inStock ?? this.inStock,
        minPrice: minPrice == null ? this.minPrice : minPrice(),
        maxPrice: maxPrice == null ? this.maxPrice : maxPrice(),
        sellers: sellers ?? this.sellers,
      );

  /// Without a price in another currency, and without shops that may not be
  /// there.
  ShopFilters forNewPlace() => copyWith(
        minPrice: () => null,
        maxPrice: () => null,
        sellers: const {},
      );

  /// How many differ from [start].
  int changesFrom(ShopFilters start) => [
        product?.id != start.product?.id,
        comparesPicture != start.comparesPicture,
        hasSameColor != start.hasSameColor,
        shipsHere != start.shipsHere,
        isLocal != start.isLocal,
        inStock != start.inStock,
        minPrice != null || maxPrice != null,
        sellers.isNotEmpty,
      ].where((isChanged) => isChanged).length;
}

/// Gives the new filters, or null when they stay as they are.
Future<ShopFilters?> chooseShopFilters(
  BuildContext context, {
  required ShopFilters filters,
  required ShopFilters start,
  required UserPlace place,
  required List<String> sellers,
  String? color,
}) =>
    openTool<ShopFilters>(
      context,
      (_) => _Filters(
        filters: filters,
        start: start,
        place: place,
        sellers: sellers,
        color: color,
      ),
    );

class _Filters extends StatefulWidget {
  const _Filters({
    required this.filters,
    required this.start,
    required this.place,
    required this.sellers,
    required this.color,
  });

  final ShopFilters filters;
  final ShopFilters start;
  final UserPlace place;
  final List<String> sellers;
  final String? color;

  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  late ShopFilters _filters = widget.filters;
  late final _min = TextEditingController(text: _text(_filters.minPrice));
  late final _max = TextEditingController(text: _text(_filters.maxPrice));

  static String _text(double? price) =>
      price?.toStringAsFixed(price % 1 == 0 ? 0 : 2) ?? '';

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _change(ShopFilters filters) => setState(() => _filters = filters);

  void _reset() {
    _min.clear();
    _max.clear();
    _change(widget.start);
  }

  void _apply() {
    var (min, max) = (double.tryParse(_min.text), double.tryParse(_max.text));
    if (min != null && max != null && min > max) (min, max) = (max, min);
    Navigator.pop(
      context,
      _filters.copyWith(minPrice: () => min, maxPrice: () => max),
    );
  }

  @override
  Widget build(BuildContext context) {
    final country = widget.place.countryName;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const ToolAppBar(title: 'Filters'),
      body: Column(
        children: [
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: ListView(
                padding: const EdgeInsets.all(Gaps.m),
                children: [
                  _title('Match'),
                  Wrap(
                    spacing: Gaps.s,
                    runSpacing: Gaps.s,
                    children: [
                      for (final (label, comparesPicture) in const [
                        ('Looks like my design', true),
                        ('Same words only', false),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _filters.comparesPicture == comparesPicture,
                          onSelected: (_) => _change(
                            _filters.copyWith(comparesPicture: comparesPicture),
                          ),
                        ),
                    ],
                  ),
                  if (widget.color != null)
                    _switch(
                      'Only ${widget.color!.toLowerCase()} products',
                      _filters.hasSameColor,
                      (value) => _filters.copyWith(hasSameColor: value),
                    ),
                  const SizedBox(height: Gaps.l),
                  _title('Product'),
                  Wrap(
                    spacing: Gaps.s,
                    runSpacing: Gaps.s,
                    children: [
                      for (final product in [null, ...Catalog.current.products])
                        ChoiceChip(
                          label: Text(product?.name ?? 'Everything'),
                          selected: _filters.product?.id == product?.id,
                          onSelected: (_) => _change(
                            _filters.copyWith(product: () => product),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gaps.l),
                  _title('Delivery and stock'),
                  _switch(
                    'Delivers to $country',
                    _filters.shipsHere,
                    (value) => _filters.copyWith(shipsHere: value),
                    note: 'Off: also shows shops that did not confirm it',
                  ),
                  _switch(
                    'Sent from $country',
                    _filters.isLocal,
                    (value) => _filters.copyWith(isLocal: value),
                  ),
                  _switch(
                    'In stock',
                    _filters.inStock,
                    (value) => _filters.copyWith(inStock: value),
                  ),
                  const SizedBox(height: Gaps.l),
                  _title('Price in ${widget.place.currency}'),
                  Row(
                    spacing: Gaps.m,
                    children: [
                      Expanded(child: _price(_min, 'From')),
                      Expanded(child: _price(_max, 'To')),
                    ],
                  ),
                  if (widget.sellers.length > 1) ...[
                    const SizedBox(height: Gaps.l),
                    _title('Shops in these results'),
                    Wrap(
                      spacing: Gaps.s,
                      runSpacing: Gaps.s,
                      children: [
                        for (final seller in widget.sellers)
                          FilterChip(
                            label: Text(seller),
                            selected: _filters.sellers.contains(seller),
                            onSelected: (isChosen) => _change(
                              _filters.copyWith(
                                sellers: isChosen
                                    ? {..._filters.sellers, seller}
                                    : _filters.sellers
                                        .difference(<String>{seller}),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            color: AppColors.card,
            padding: const EdgeInsets.all(Gaps.m),
            child: SafeArea(
              top: false,
              child: Row(
                spacing: Gaps.m,
                children: [
                  TextButton(onPressed: _reset, child: const Text('Reset')),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _apply,
                      child: const Text('Show products'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: Gaps.s),
        child: Text(text, style: AppTextStyles.label),
      );

  Widget _switch(
    String label,
    bool value,
    ShopFilters Function(bool value) change, {
    String? note,
  }) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: note == null ? null : Text(note, style: AppTextStyles.small),
        value: value,
        onChanged: (value) => _change(change(value)),
      );

  Widget _price(TextEditingController controller, String label) => TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.]'))],
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: AppColors.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
}
