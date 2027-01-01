import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:flutter/material.dart';

/// Shows the chosen place, and changes it.
class PlaceButton extends StatelessWidget {
  const PlaceButton({super.key, required this.place, required this.onTap});

  final UserPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        backgroundColor: AppColors.card,
      ),
      icon: const Icon(Icons.place_outlined, size: 20),
      label: Text(
        place.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        semanticsLabel: 'Change location, now ${place.label}',
      ),
    );
  }
}
