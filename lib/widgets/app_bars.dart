import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// The frosted bar at the top of a page.
class PageAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PageAppBar({super.key, required this.title, this.leading, this.action});

  final String title;
  final Widget? leading;
  final Widget? action;

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(width: 3, color: Colors.white)),
      ),
      child: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        toolbarHeight: 67,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.panel,
        title: Text(title, style: AppTextStyles.pageTitle),
        leading: leading,
        actions: [if (action != null) action!],
      ),
    );
  }
}

/// The bar of a design tool, with a close button and "Done".
class ToolAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ToolAppBar({super.key, required this.title, this.onDone});

  final String title;
  final VoidCallback? onDone;

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      centerTitle: true,
      toolbarHeight: 70,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      title: Text(
        title,
        style: const TextStyle(fontSize: 24, color: Colors.black),
      ),
      leading: AppCloseButton(onPressed: () => Navigator.pop(context)),
      actions: [
        if (onDone != null)
          AppBarButton(label: 'Done', outlined: true, onPressed: onDone),
      ],
    );
  }
}

class AppCloseButton extends StatelessWidget {
  const AppCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Close',
        icon: const Icon(Icons.close_rounded, color: AppColors.icon, size: 30),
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
          height: 39,
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: outlined ? Colors.white : AppColors.primary,
              foregroundColor: outlined ? AppColors.primary : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.primary),
              ),
              textStyle: const TextStyle(fontSize: 16),
              elevation: 1,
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
        color: const Color(0xB3FAFAFA),
        border: Border.all(color: Colors.white, width: 2),
        borderRadius: BorderRadius.circular(4),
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
