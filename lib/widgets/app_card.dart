import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// A white card that can be tapped. It rises a little under a mouse.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.onTap,
    required this.child,
    this.isSelected = false,
  });

  final VoidCallback onTap;
  final Widget child;
  final bool isSelected;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      selected: widget.isSelected ? true : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: _isHovered ? 0.14 : 0.05),
              blurRadius: _isHovered ? 18 : 8,
              offset: Offset(0, _isHovered ? 6 : 2),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            width: widget.isSelected ? 2 : 1,
            color: widget.isSelected ? AppColors.primary : AppColors.divider,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHover: (isHovered) => setState(() => _isHovered = isHovered),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
