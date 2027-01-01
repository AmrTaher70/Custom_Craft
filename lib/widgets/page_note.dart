import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// A few words in the middle of a page, such as why a list is empty, and what
/// can be done about it.
class PageNote extends StatelessWidget {
  const PageNote({super.key, this.text, this.action, this.onAction});

  final String? text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gaps.l),
      child: Column(
        spacing: Gaps.m,
        children: [
          if (text != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Text(
                text!,
                textAlign: TextAlign.center,
                style: AppTextStyles.small.copyWith(fontSize: 16),
              ),
            ),
          if (action != null)
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}
