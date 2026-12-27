import 'package:custom_craft/core/assets.dart';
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
      height: 96,
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage(AssetsData.navBarBackground),
          fit: BoxFit.fill,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          _Tab(
            icon: Icons.home_outlined,
            label: 'Home',
            isSelected: current == HomeTab.home,
            onTap: () => backToHome(context),
          ),
          const Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Customize',
                  style: TextStyle(fontSize: 16, color: AppColors.mutedText),
                ),
              ),
            ),
          ),
          _Tab(
            icon: Icons.person_2_outlined,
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
            children: [
              Icon(icon, color: color, size: 32),
              Text(label, style: TextStyle(fontSize: 16, color: color)),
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
        onPressed: () => openPage(context, const ProductScreen()),
        child: const Icon(Icons.add),
      );
}
