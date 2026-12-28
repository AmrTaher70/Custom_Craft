import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// Keeps a section of a scrolling page at a readable width, with the same
/// space at both sides everywhere.
class WideContent extends StatelessWidget {
  const WideContent({super.key, required this.child, this.isPadded = true});

  static const maxWidth = 1080.0;

  final Widget child;

  /// False for rows that scroll sideways to the edge of the screen.
  final bool isPadded;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: isPadded ? Gaps.m : 0),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}
