import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/material.dart';

/// Shows [child] once the product is there.
class StudioLoader extends StatelessWidget {
  const StudioLoader({
    super.key,
    required this.studio,
    required this.onFlatEditor,
    required this.child,
  });

  final StudioController studio;

  /// For devices without 3D.
  final VoidCallback onFlatEditor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: studio,
      builder: (_, __) {
        if (studio.isReady) return child;
        if (studio.error == null) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: onFlatEditor,
                  child: const Text('Use the 2D editor'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The soft light behind the product.
class StudioBackdrop extends StatelessWidget {
  const StudioBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.2),
          radius: 1.1,
          colors: [Color(0xffF6F8F8), Color(0xffD5DFE1)],
        ),
      ),
    );
  }
}
