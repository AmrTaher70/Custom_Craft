import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// The row of design tools at the bottom of both editors.
class ToolButtons extends StatelessWidget {
  const ToolButtons({super.key, required this.tools});

  final List<(String, IconData, VoidCallback)> tools;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                children: [
                  for (final (label, icon, onTap) in tools)
                    Expanded(
                      child: InkResponse(
                        onTap: onTap,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, size: 24, color: AppColors.ink),
                            const SizedBox(height: 6),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              child: FittedBox(
                                child: Text(
                                  label,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.icon,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
