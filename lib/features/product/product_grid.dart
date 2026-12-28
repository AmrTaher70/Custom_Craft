import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/product/product_page.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:custom_craft/widgets/product_picture.dart';
import 'package:custom_craft/widgets/wide_content.dart';
import 'package:flutter/material.dart';

/// Shows a 3D product, or opens the editor of one that only has pictures.
void openProduct(BuildContext context, Product product) {
  if (product.is3D) {
    openPage(context, ProductPage(product: product));
  } else {
    openFlatEditor(context, product);
  }
}

/// All products, with buttons to see one category.
class ProductGrid extends StatefulWidget {
  const ProductGrid({super.key});

  @override
  State<ProductGrid> createState() => _ProductGridState();
}

class _ProductGridState extends State<ProductGrid> {
  /// Null shows all of them.
  String? _category;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Catalog.changes,
      builder: (_, __) => _products(Catalog.current),
    );
  }

  Widget _products(Catalog catalog) {
    final products = [
      for (final product in catalog.offered)
        if (_category == null || product.category == _category) product,
    ];
    return Column(
      children: [
        WideContent(
          isPadded: false,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
            child: Row(
              spacing: Gaps.s,
              children: [
                for (final category in [null, ...catalog.categories])
                  ChoiceChip(
                    label: Text(category?.name ?? 'All'),
                    selected: category?.id == _category,
                    onSelected: (_) => setState(() => _category = category?.id),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Gaps.m),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, if (current != null) current],
          ),
          child: WideContent(
            key: ValueKey(_category),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                // Larger text gets more room.
                mainAxisExtent:
                    176 + MediaQuery.textScalerOf(context).scale(40),
                mainAxisSpacing: Gaps.m,
                crossAxisSpacing: Gaps.m,
              ),
              itemCount: products.length,
              itemBuilder: (_, i) => _ProductCard(product: products[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => openProduct(context, product),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: AppColors.stage,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: ProductPicture(product.picture),
                    ),
                  ),
                  Positioned(
                      right: 10, top: 10, child: _Badge(is3D: product.is3D)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.label,
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.is3D});

  final bool is3D;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: is3D ? AppColors.ink : AppColors.card,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        is3D ? '3D' : '2D',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: is3D ? Colors.white : AppColors.mutedText,
        ),
      ),
    );
  }
}
