import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// The bar at the top of a page.
class PageAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PageAppBar({
    super.key,
    required this.title,
    this.note,
    this.leading,
    this.action,
  });

  final String title;

  /// A few small words under the title.
  final String? note;
  final Widget? leading;
  final Widget? action;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      centerTitle: true,
      toolbarHeight: preferredSize.height,
      scrolledUnderElevation: 0,
      backgroundColor: AppColors.page,
      title: Column(
        children: [
          Text(title, style: AppTextStyles.pageTitle),
          if (note != null)
            Text(note!, style: AppTextStyles.small.copyWith(fontSize: 12)),
        ],
      ),
      leading: leading,
      actions: [if (action != null) action!],
    );
  }
}

/// The bar of a design tool, with a close button and "Done".
class ToolAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ToolAppBar({super.key, required this.title, this.onDone});

  final String title;
  final VoidCallback? onDone;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      centerTitle: true,
      toolbarHeight: 60,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      title: Text(
        title,
        style: AppTextStyles.pageTitle,
      ),
      leading: AppCloseButton(onPressed: () => Navigator.pop(context)),
      actions: [
        if (onDone != null)
          AppBarButton(label: 'Done', outlined: true, onPressed: onDone),
      ],
    );
  }
}

class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_rounded, color: AppColors.icon),
        onPressed: onPressed ?? () => Navigator.pop(context),
      );
}

class AppCloseButton extends StatelessWidget {
  const AppCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Close',
        icon: const Icon(Icons.close_rounded, color: AppColors.icon, size: 26),
        onPressed: onPressed,
      );
}

class AppBarButton extends StatelessWidget {
  const AppBarButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Center(
        child: SizedBox(
          height: 40,
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: outlined ? Colors.white : AppColors.primary,
              foregroundColor: outlined ? AppColors.primary : Colors.white,
              side: outlined
                  ? const BorderSide(color: AppColors.divider)
                  : BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

/// The small square back button on the account pages.
class SquareBackButton extends StatelessWidget {
  const SquareBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      width: 44,
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(12),
      ),
      child: IconButton(
        tooltip: 'Back',
        padding: EdgeInsets.zero,
        onPressed: onPressed ?? () => Navigator.maybePop(context),
        icon: const Icon(Icons.arrow_back_outlined, color: AppColors.primary),
      ),
    );
  }
}
