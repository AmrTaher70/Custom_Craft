import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/product/product_grid.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/material.dart';

/// Where a new design starts: choosing what to decorate.
class ProductScreen extends StatelessWidget implements WidePage {
  const ProductScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageAppBar(
        title: 'Choose a product',
        leading: AppBackButton(),
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: Gaps.s, bottom: Gaps.xl),
        children: const [ProductGrid()],
      ),
    );
  }
}
