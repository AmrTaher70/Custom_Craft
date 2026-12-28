import 'dart:ui';

import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/widgets/stitched_ring.dart';
import 'package:flutter/material.dart';

/// "Log in" next to a round button that sews its ring further with every page
/// and stretches into "Sign up" on the last one.
class IntroButtons extends StatelessWidget {
  const IntroButtons({
    super.key,
    required this.position,
    required this.pageCount,
    required this.isLastPage,
    required this.onNext,
    required this.onLogIn,
    required this.onSignUp,
  });

  static const _height = 76.0;
  static const _logInWidth = 112.0;
  static const _ringGap = 8.0;

  /// The scroll position in pages.
  final double position;
  final int pageCount;
  final bool isLastPage;
  final VoidCallback onNext;
  final VoidCallback onLogIn;
  final VoidCallback onSignUp;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(
      fontFamily: displayFont,
      fontSize: 19,
      fontWeight: FontWeight.w600,
    );
    // 0 while the button is round, 1 once it is fully stretched.
    final stretch = (position - (pageCount - 2)).clamp(0.0, 1.0);
    return SizedBox(
      height: _height,
      child: Row(
        children: [
          SizedBox(
            width: _logInWidth,
            height: 56,
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: label,
              ),
              onPressed: onLogIn,
              child: const Text(AppConfig.isPreview ? 'Skip' : 'Log in'),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: lerpDouble(_height, box.maxWidth, stretch),
                  height: _height,
                  child: CustomPaint(
                    painter: StitchedRingPainter(
                      color: Color.lerp(
                        AppColors.ink,
                        const Color(0x001E454E),
                        (stretch * 3).clamp(0.0, 1.0),
                      )!,
                      radius: _height / 2 - 2,
                      stitches: 30,
                      drawn: ((position + 1) / pageCount).clamp(0.0, 1.0),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: _ringGap,
                        horizontal: _ringGap * (1 - stretch),
                      ),
                      child: _button(stretch, label),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(double stretch, TextStyle label) {
    final button = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
        textStyle: label,
      ),
      onPressed: isLastPage ? onSignUp : onNext,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (stretch < 1)
            Opacity(
              opacity: (1 - stretch * 2).clamp(0.0, 1.0),
              child: const Icon(Icons.arrow_forward_rounded, size: 28),
            ),
          if (stretch > 0)
            Opacity(
              opacity: (stretch * 2 - 1).clamp(0.0, 1.0),
              child: const Text(
                AppConfig.isPreview ? 'Start' : 'Sign up',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
              ),
            ),
        ],
      ),
    );
    return isLastPage ? button : Tooltip(message: 'Next', child: button);
  }
}
