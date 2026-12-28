import 'dart:io';

import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/features/design/tools/text_tool.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'helpers.dart';

void main() {
  test('every font is in the app, with its licence', () {
    final licences = File('assets/fonts/text/LICENSES.md').readAsStringSync();
    for (final font in [...TextFonts.latin, ...TextFonts.arabic]) {
      final file = font.replaceAll(' ', '');
      expect(File('assets/fonts/text/$file-Regular.ttf').existsSync(), isTrue,
          reason: font);
      expect(licences, contains('| $file |'));
    }
  });

  test('the first letter decides how a text is read', () {
    for (final (text, direction) in [
      ('Hello', TextDirection.ltr),
      ('مرحبا', TextDirection.rtl),
      ('2026 مرحبا', TextDirection.rtl),
      ('Hello مرحبا', TextDirection.ltr),
      ('123', TextDirection.ltr),
      ('', TextDirection.ltr),
    ]) {
      expect(TextFonts.directionOf(text), direction, reason: text);
    }
    expect(TextFonts.hasArabic('Hello مرحبا'), isTrue);
    expect(TextFonts.hasArabic('Hello!'), isFalse);
  });

  group('the text tool', () {
    late String chosen;
    Future<void> open(WidgetTester tester, {String text = ''}) =>
        TestApp().open(
          tester,
          TextEditor(
            text: text,
            onDone: ({
              required text,
              required color,
              required align,
              required font,
            }) =>
                chosen = font,
          ),
        );

    testWidgets('changes to an Arabic font with the first Arabic letter',
        (tester) async {
      await open(tester);
      expect(find.text('Cairo'), findsNothing);
      await tester.enterText(find.byType(TextField), 'مرحبا');
      await tester.pumpAndSettle();
      expect(find.text('Cairo'), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.textDirection, TextDirection.rtl);

      await tester.tap(find.text('Tajawal'));
      await tester.enterText(find.byType(TextField), 'مرحبا بك');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      // The letters on the cards are still being loaded.
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();
      expect(chosen, 'Tajawal');
    });

    testWidgets('keeps the font when the other list is opened', (tester) async {
      await open(tester);
      await tester.tap(find.text('Arabic'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(chosen, 'Bitter');
    });
  });
}
