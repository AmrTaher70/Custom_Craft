import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// The dark studio in which a design waits, and the daylight that real things
/// stand in. [light] goes from one to the other.
class JourneyBackdrop extends StatelessWidget {
  const JourneyBackdrop({
    super.key,
    this.light = 0,
    this.center = const Alignment(0, -0.25),
  });

  final double light;

  /// Where the lamp points.
  final Alignment center;

  static const lamp = Color(0xff37707B);
  static const shade = Color(0xff12313A);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          // Daylight is everywhere, a lamp is not.
          radius: 0.95 + light,
          colors: [
            Color.lerp(lamp, AppColors.page, light)!,
            Color.lerp(AppColors.ink, AppColors.page, light)!,
            Color.lerp(shade, AppColors.page, light)!,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// Text in the dark studio.
abstract final class JourneyText {
  static const headline = TextStyle(
    fontSize: 32,
    height: 1.1,
    letterSpacing: -0.4,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );
  static const body = TextStyle(
    fontSize: 17,
    height: 1.35,
    color: Color(0xffC5DEDF),
  );
  static const small = TextStyle(
    fontSize: 14,
    height: 1.35,
    color: Color(0xffC5DEDF),
  );
}

/// The one thing to do next, on dark ground.
class JourneyButton extends StatelessWidget {
  const JourneyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
          minimumSize: const Size(64, 54),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            Flexible(child: Text(label, textAlign: TextAlign.center)),
            if (icon != null) Icon(icon, size: 20),
          ],
        ),
      );
}

/// A quiet button on dark ground.
class JourneyLink extends StatelessWidget {
  const JourneyLink({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
        ),
        icon: icon == null ? null : Icon(icon, size: 19),
        label: Text(label, textAlign: TextAlign.center),
      );
}

/// Back or close, on dark ground.
class JourneyBack extends StatelessWidget {
  const JourneyBack({super.key, this.onPressed, this.isClose = false});

  final VoidCallback? onPressed;
  final bool isClose;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: isClose ? 'Close' : 'Back',
        color: Colors.white,
        style: IconButton.styleFrom(backgroundColor: const Color(0x6612313A)),
        icon: Icon(isClose ? Icons.close_rounded : Icons.arrow_back_rounded),
        onPressed: onPressed ?? () => Navigator.pop(context),
      );
}

/// Whether the device asks for pages without movement.
bool isStill(BuildContext context) => MediaQuery.disableAnimationsOf(context);
