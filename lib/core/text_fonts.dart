import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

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
    // Flutter draws the text again when its font arrives.
    load(font, text).ignore();
    return TextStyle(
      fontFamily: _familyOf(font),
      fontFamilyFallback: [
        if (font != arabic.first && hasArabic(text)) _familyOf(arabic.first),
      ],
      fontSize: fontSize,
      color: color,
    );
  }

  /// Completes when all fonts of [text] can be drawn.
  static Future<void> load(String font, String text) => Future.wait([
        _load(font),
        if (hasArabic(text)) _load(arabic.first),
      ]);

  /// Not the plain name, because Flutter has a Roboto of its own.
  static String _familyOf(String font) => '$font for products';

  static final Map<String, Future<void>> _loads = {};

  // Only fonts that are seen are fetched, which matters in browsers.
  static Future<void> _load(String font) => _loads[font] ??= () async {
        try {
          final file = font.replaceAll(' ', '');
          final loader = FontLoader(_familyOf(font))
            ..addFont(rootBundle.load('assets/fonts/text/$file-Regular.ttf'));
          await loader.load();
        } catch (_) {
          _loads.remove(font)?.ignore();
          rethrow;
        }
      }();
}
