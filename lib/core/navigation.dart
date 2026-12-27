import 'package:flutter/material.dart';

Route<T> _fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    );

/// Opens [page] on top of the current one.
Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(_fadeRoute(page));

/// Opens [page] and closes everything behind it.
void restartAt(BuildContext context, Widget page) => Navigator.of(context)
    .pushAndRemoveUntil<void>(_fadeRoute(page), (_) => false);

/// Closes every page above the first one, which is Home once the app is open.
void backToHome(BuildContext context) =>
    Navigator.of(context).popUntil((route) => route.isFirst);

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
