import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/product.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

/// Where a new design starts: choosing what to decorate.
class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PageAppBar(
          title: 'Choose a Blank',
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back, color: AppColors.icon),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          padding: const EdgeInsets.all(20),
          children: [
            for (final product in Product.all) _ProductCard(product: product),
          ],
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product});

  final Product product;

  void _open(BuildContext context) {
    final studioId = product.studioId;
    if (studioId != null) {
      openPage(context, StudioScreen(productId: studioId));
    } else {
      openFlatEditor(context, product);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x1AADADAD),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(product.front),
                  ),
                  Align(
                    alignment: Alignment.topRight,
                    child: _Badge(is3D: product.studioId != null),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              height: 33,
              color: const Color(0xffFAFAFA),
              alignment: Alignment.center,
              child: Text(
                product.name,
                style: const TextStyle(fontSize: 16, color: Colors.black),
              ),
            ),
          ],
        ),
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
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: is3D ? AppColors.ink : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.ink),
      ),
      child: Text(
        is3D ? '3D' : '2D',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: is3D ? Colors.white : AppColors.ink,
        ),
      ),
    );
  }
}
