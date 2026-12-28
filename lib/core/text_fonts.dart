import 'package:flutter/painting.dart';
import 'package:google_fonts/google_fonts.dart';

/// The fonts for text on products. Their files are in `assets/fonts/text/`.
abstract final class TextFonts {
  static const latin = [
    'Roboto',
    'Open Sans',
    'Lato',
    'Raleway',
    'Montserrat',
    'Oswald',
    'Merriweather',
    'Ubuntu',
    'Zilla Slab',
    'Bitter',
    'Anton',
    'Teko',
    'Dancing Script',
    'Pacifico',
    'Shadows Into Light',
    'Righteous',
    'Merienda',
    'Rubik Moonrocks',
  ];

  /// These have Latin letters too, so one text can mix both.
  static const arabic = [
    'Cairo',
    'Tajawal',
    'Almarai',
    'Alexandria',
    'IBM Plex Sans Arabic',
    'Readex Pro',
    'Changa',
    'El Messiri',
    'Reem Kufi',
    'Kufam',
    'Baloo Bhaijaan 2',
    'Marhey',
    'Lemonada',
    'Lalezar',
  ];

  static final _arabicLetter = RegExp(
    '[\u0620-\u065F\u066E-\u06D3\u06FA-\u06FF\u0750-\u077F\u08A0-\u08FF'
    '\uFB50-\uFDFF\uFE70-\uFEFC]',
  );
  static final _letter = RegExp(r'\p{L}', unicode: true);

  static bool hasArabic(String text) => _arabicLetter.hasMatch(text);

  /// The way [text] is read, which its first letter decides.
  static TextDirection directionOf(String text) {
    final first = _letter.firstMatch(text)?[0];
    return first != null && hasArabic(first)
        ? TextDirection.rtl
        : TextDirection.ltr;
  }

  /// [font] for [text]. Arabic letters that it does not have come from the
  /// first Arabic font instead of being left out.
  static TextStyle style(
    String font,
    String text, {
    double? fontSize,
    Color? color,
  }) {
    final style = GoogleFonts.getFont(font, fontSize: fontSize, color: color);
    if (font == arabic.first || !hasArabic(text)) return style;
    return style.copyWith(
      fontFamilyFallback: [GoogleFonts.getFont(arabic.first).fontFamily!],
    );
  }

  /// Completes when all fonts of [text] can be drawn.
  static Future<void> load(String font, String text) =>
      GoogleFonts.pendingFonts([
        GoogleFonts.getFont(font),
        if (hasArabic(text)) GoogleFonts.getFont(arabic.first),
      ]);
}
