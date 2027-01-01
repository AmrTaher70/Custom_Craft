import 'package:flutter/material.dart';

/// A page that uses the whole width of a large window.
abstract interface class WidePage {}

/// A [Builder] of a [WidePage].
class WideBuilder extends Builder implements WidePage {
  const WideBuilder({super.key, required super.builder});
}

/// Most pages are designed for phones, so wide windows show them as a centred
/// column. A [WidePage] is left alone.
Widget framed(Widget page) => page is WidePage ? page : PhoneFrame(child: page);

class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  static const maxWidth = 480.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= maxWidth) return child;
    return ColoredBox(
      color: const Color(0xffE3EAEB),
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: MediaQuery(
            data: media.copyWith(size: Size(maxWidth, media.size.height)),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}
