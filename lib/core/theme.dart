import 'package:flutter/material.dart';

abstract final class AppColors {
  /// The dark teal of the opening screens. The native launch screens use it too.
  static const ink = Color(0xff1E454E);
  static const primary = Color(0xff2B6673);
  static const mint = Color(0xffA9DAD5);

  /// A light tint of [mint], behind what is selected.
  static const tint = Color(0xffDCF0EE);
  static const orange = Color(0xffF58A2B);
  static const red = Color(0xffE4474B);
  static const yellow = Color(0xffF7C948);
  static const sky = Color(0xff6BB3C4);

  static const page = Color(0xffF4F7F7);
  static const card = Colors.white;

  /// Behind products, on cards and in the studio.
  static const stage = Color(0xffE9EFF0);
  static const icon = Color(0xff24383D);
  static const mutedText = Color(0xff5F7276);
  static const divider = Color(0xffDCE4E5);
  static const field = Color(0xffEEF3F3);
}

/// Distances between things, so that every page has the same rhythm.
abstract final class Gaps {
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;
}

/// Black or white, whichever can be seen on [background].
Color readableOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.light
        ? AppColors.ink
        : Colors.white;

abstract final class AppTextStyles {
  static const headline = TextStyle(
    fontSize: 30,
    height: 1.1,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );
  static const pageTitle = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );
  static const sectionTitle = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );
  static const label = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );
  static const small = TextStyle(
    fontSize: 14,
    height: 1.35,
    color: AppColors.mutedText,
  );
  static const hint = TextStyle(fontSize: 17, color: AppColors.mutedText);
}

/// The rounded typeface of the whole app, bundled so it never pops in.
const displayFont = 'Gabarito';

ThemeData buildAppTheme() {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const buttonText = TextStyle(
    fontFamily: displayFont,
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );
  return ThemeData(
    fontFamily: displayFont,
    // Browsers on computers would get smaller buttons.
    visualDensity: VisualDensity.standard,
    scaffoldBackgroundColor: AppColors.page,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: AppColors.page,
      onSurface: AppColors.icon,
      secondaryContainer: AppColors.tint,
      onSecondaryContainer: AppColors.ink,
      outline: const Color(0xffB4C3C6),
      outlineVariant: AppColors.divider,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.45),
        disabledForegroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        minimumSize: const Size(64, 48),
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: Color(0xffB4C3C6)),
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: buttonText.copyWith(fontSize: 15),
      ),
    ),
    chipTheme: const ChipThemeData(
      showCheckmark: false,
      backgroundColor: AppColors.card,
      selectedColor: AppColors.ink,
      side: BorderSide(color: AppColors.divider),
      shape: StadiumBorder(),
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      labelStyle: TextStyle(
        fontFamily: displayFont,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: AppColors.icon,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: displayFont,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.card),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme:
        const BottomSheetThemeData(backgroundColor: AppColors.page),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
    ),
  );
}
