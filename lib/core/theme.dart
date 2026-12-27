import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xff5B8F9A);
  static const icon = Color(0xff2E2E2E);
  static const mutedText = Color(0xff8E8E8E);
  static const divider = Color(0xffD8D8D8);
  static const field = Color(0xffF3F3F3);

  /// The dark teal of the opening screens. The native launch screens use it too.
  static const ink = Color(0xff1E454E);
  static const orange = Color(0xffF58A2B);
  static const red = Color(0xffE4474B);
  static const yellow = Color(0xffF7C948);
  static const mint = Color(0xffA9DAD5);
  static const sky = Color(0xff6BB3C4);

  /// The frosted panels drawn over the background image.
  static const panel = Color(0x99FAFAFA);
}

abstract final class AppTextStyles {
  static const pageTitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: Colors.black,
  );
  static const sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w500,
    color: Colors.black,
  );
  static const hint = TextStyle(fontSize: 18, color: AppColors.mutedText);
}

/// The rounded typeface of the opening screens, bundled so it never pops in.
const displayFont = 'Gabarito';

ThemeData buildAppTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.primary,
        disabledForegroundColor: Colors.white,
        elevation: 2,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w400),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
    ),
  );
}
