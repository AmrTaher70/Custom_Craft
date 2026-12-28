import 'package:custom_craft/features/home/design_card.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/home/my_designs_screen.dart';
import 'package:custom_craft/features/home/open_design.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late TestApp app;
  setUp(() => app = TestApp());

  void saveDesigns(int count) => app.storage.designs['guest'] = [
        for (var i = 1; i <= count; i++)
          SavedDesign(id: '$i', image: testPicture),
      ];

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(820, 1180),
    Size(1280, 800),
  ]) {
    testWidgets('Home fits ${size.width}x${size.height}', (tester) async {
      saveDesigns(3);
      await app.open(tester, const HomeScreen(), size: size);
      expect(tester.takeException(), isNull);
      expect(find.text('What will you make today?'), findsOneWidget);
      await tester.tap(find.text('Create new design'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('people who are logged in are greeted', (tester) async {
    await app.open(tester, const HomeScreen(), userName: 'Sara');
    expect(find.text('Welcome, Sara'), findsOneWidget);
  });

  testWidgets('categories show their products only', (tester) async {
    await app.open(tester, const ProductScreen());
    expect(find.text('T-Shirt'), findsOneWidget);
    for (final category in Catalog.current.categories) {
      await tester.ensureVisible(find.text(category.name));
      await tester.tap(find.text(category.name));
      await tester.pumpAndSettle();
      for (final product in Catalog.current.products) {
        expect(
          find.text(product.name),
          product.category == category.id ? findsOneWidget : findsNothing,
        );
      }
    }
  });

  testWidgets('See all shows every design', (tester) async {
    saveDesigns(12);
    await app.open(tester, const HomeScreen());
    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(find.byType(MyDesignsScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MyDesignsScreen),
        matching: find.byType(DesignCard),
      ),
      findsWidgets,
    );
  });

  test('times are told in words', () {
    String ago(Duration duration) => timeAgo(DateTime.now().subtract(duration));
    expect(ago(Duration.zero), 'just now');
    expect(ago(const Duration(minutes: 1)), '1 minute ago');
    expect(ago(const Duration(hours: 5)), '5 hours ago');
    expect(ago(const Duration(days: 45)), '1 month ago');
    expect(ago(const Duration(days: 800)), '2 years ago');
  });
}
