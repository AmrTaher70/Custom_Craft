import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/features/account/profile_screen.dart';
import 'package:flutter/material.dart';

enum HomeTab { home, profile }

/// The bar at the bottom of Home and Profile.
class HomeNavigationBar extends StatelessWidget {
  const HomeNavigationBar({super.key, required this.current});

  final HomeTab current;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Tab(
                icon: current == HomeTab.home
                    ? Icons.home_rounded
                    : Icons.home_outlined,
                label: 'Home',
                isSelected: current == HomeTab.home,
                onTap: () => backToHome(context),
              ),
              const SizedBox(width: 72),
              _Tab(
                icon: current == HomeTab.profile
                    ? Icons.person_rounded
                    : Icons.person_outline_rounded,
                label: 'Profile',
                isSelected: current == HomeTab.profile,
                onTap: () {
                  if (current != HomeTab.profile) {
                    openPage(context, const ProfileScreen());
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.primary : AppColors.mutedText;
    return InkResponse(
      onTap: onTap,
      child: SizedBox(
        width: 72,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 27),
              Text(label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: color,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

/// The round "+" button that starts a new design.
class NewDesignButton extends StatelessWidget {
  const NewDesignButton({super.key});

  @override
  Widget build(BuildContext context) => FloatingActionButton(
        tooltip: 'New design',
        shape: const CircleBorder(),
        elevation: 2,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => openPage(context, const ProductScreen()),
        child: const Icon(Icons.add_rounded, size: 30),
      );
}
