import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/material.dart';

/// Shows [child] once the product is there.
class StudioLoader extends StatelessWidget {
  const StudioLoader({
    super.key,
    required this.studio,
    required this.onFlatEditor,
    required this.child,
    this.whileLoading,
  });

  final StudioController studio;

  /// For devices without 3D.
  final ValueChanged<Product> onFlatEditor;
  final Widget child;

  /// Takes the place of the usual note once the product is known. It is not
  /// used when the product cannot be shown.
  final Widget? whileLoading;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: studio,
      builder: (_, __) {
        if (studio.isReady) return child;
        if (studio.error == null) {
          if (studio.hasProduct && whileLoading != null) return whileLoading!;
          return const _Late(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Preparing the 3D model', style: AppTextStyles.hint),
              ],
            ),
          );
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'This device could not show the 3D model.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.sectionTitle,
                ),
                if (studio.hasProduct && studio.product.photos != null) ...[
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => onFlatEditor(studio.product),
                    child: const Text('Use the 2D editor'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows [child] only when the wait gets long enough to notice. Otherwise it
/// would flash by.
class _Late extends StatelessWidget {
  const _Late({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TweenAnimationBuilder(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: const Interval(0.6, 1),
        builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
        child: child,
      ),
    );
  }
}

/// The soft light behind the product.
class StudioBackdrop extends StatelessWidget {
  const StudioBackdrop({super.key});

  static const gradient = RadialGradient(
    center: Alignment(0, -0.2),
    radius: 1.1,
    colors: [Color(0xffF6F8F8), Color(0xffD5DFE1)],
  );

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(gradient: gradient),
    );
  }
}
