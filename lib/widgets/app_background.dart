import 'package:custom_craft/core/assets.dart';
import 'package:flutter/material.dart';

/// The pastel background behind every page.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage(AssetsData.background),
          fit: BoxFit.cover,
        ),
      ),
      child: child,
    );
  }
}
