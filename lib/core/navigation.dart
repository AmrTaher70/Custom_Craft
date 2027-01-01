import 'dart:math' as math;

import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/material.dart';

Route<T> _fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => framed(page),
      transitionsBuilder: (_, animation, __, child) {
        final arrival = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.025), end: Offset.zero)
                .animate(arrival),
            child: child,
          ),
        );
      },
    );

Route<T> _circleRoute<T>(Widget page, Alignment center) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 750),
      pageBuilder: (_, __, ___) => framed(page),
      transitionsBuilder: (_, animation, __, child) => ClipPath(
        clipper: _CircleClipper(
          CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic),
          center,
        ),
        child: child,
      ),
    );

class _CircleClipper extends CustomClipper<Path> {
  _CircleClipper(this.progress, this.center) : super(reclip: progress);

  final Animation<double> progress;
  final Alignment center;

  @override
  Path getClip(Size size) {
    if (progress.isCompleted) return Path()..addRect(Offset.zero & size);
    final middle = center.alongSize(size);
    final farthestCorner = Offset(
      math.max(middle.dx, size.width - middle.dx),
      math.max(middle.dy, size.height - middle.dy),
    );
    return Path()
      ..addOval(
        Rect.fromCircle(
          center: middle,
          radius: farthestCorner.distance * progress.value,
        ),
      );
  }

  @override
  bool shouldReclip(_CircleClipper old) =>
      old.progress != progress || old.center != center;
}

/// Opens [page] on top of the current one.
Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(_fadeRoute(page));

/// Opens [page] in the place of the current one.
void replacePage(BuildContext context, Widget page) =>
    Navigator.of(context).pushReplacement<void, void>(_fadeRoute(page));

/// Opens [page] and closes everything behind it.
///
/// With [revealFrom], the page appears in a circle that grows from that point
/// instead of fading in.
///
/// When it [isInstant], it is simply there.
void restartAt(
  BuildContext context,
  Widget page, {
  Alignment? revealFrom,
  bool isInstant = false,
}) =>
    Navigator.of(context).pushAndRemoveUntil<void>(
      isInstant
          ? PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              pageBuilder: (_, __, ___) => framed(page),
            )
          : revealFrom == null
              ? _fadeRoute(page)
              : _circleRoute(page, revealFrom),
      (_) => false,
    );

/// Closes every page above the first one, which is Home once the app is open.
void backToHome(BuildContext context) =>
    Navigator.of(context).popUntil((route) => route.isFirst);

/// A message that [isShort] leaves what it covers free again quickly.
void showMessage(
  BuildContext context,
  String message, {
  bool isShort = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: Duration(milliseconds: isShort ? 1600 : 4000),
    ));
}
