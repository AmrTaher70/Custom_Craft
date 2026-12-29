import 'dart:convert';

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/features/design/design_screen.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/services/ai_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'helpers.dart';

void main() {
  late TestApp app;
  setUp(() => app = TestApp());

  /// Every product of the app has a 3D model now. The catalog may still get some
  /// that only have photos.
  Future<void> useFlatProducts(WidgetTester tester) async {
    final own = Catalog.current;
    addTearDown(() => Catalog.current = own);
    final json = (await tester.runAsync(
      () async => jsonDecode(await rootBundle.loadString(Catalog.path)),
    )) as Map<String, dynamic>;
    for (final product in (json['products'] as List).cast<Map>()) {
      if (const ['baby_tshirt', 'cover'].contains(product['id'])) {
        product.remove('styles');
      }
    }
    Catalog.current = Catalog.fromJson(json);
  }

  DesignModel designOf(WidgetTester tester) =>
      tester.element(find.byType(MaterialApp)).read<DesignModel>();

  Finder pictures() => find.descendant(
        of: find.byType(GridView),
        matching: find.byType(GestureDetector),
      );

  testWidgets('products without a model open in the 2D editor', (tester) async {
    await useFlatProducts(tester);
    await app.open(tester, const ProductScreen());
    final flat = Catalog.current.products.where((p) => !p.is3D);
    expect(flat, hasLength(2));
    for (final product in flat) {
      await tester.ensureVisible(find.text(product.name));
      await tester.tap(find.text(product.name));
      await tester.pumpAndSettle();
      expect(find.byType(DesignScreen), findsOneWidget);
      expect(designOf(tester).product, product);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductScreen), findsOneWidget);
    }
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 800)]) {
    testWidgets('the editor fits ${size.width}x${size.height}', (tester) async {
      await app.open(tester, const DesignScreen(), size: size);
      expect(tester.takeException(), isNull);
      for (final tool in ['AI', 'Color', 'Shapes', 'Icons', 'Photos']) {
        await tester.tap(find.text(tool));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Close').last);
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('tapping a selected icon or shape removes it', (tester) async {
    await app.open(tester, const DesignScreen());
    for (final (tool, layer) in [
      ('Shapes', DesignLayer.shape),
      ('Icons', DesignLayer.icon),
    ]) {
      await tester.tap(find.text(tool));
      await tester.pumpAndSettle();
      await tester.tap(pictures().first);
      await tester.pumpAndSettle();
      expect(designOf(tester).layers, [layer]);
      await tester.tap(pictures().first);
      await tester.pumpAndSettle();
      expect(designOf(tester).layers, isEmpty);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('dragging moves only the active layer', (tester) async {
    await app.open(tester, const DesignScreen());
    final design = designOf(tester)
      ..setShape(AssetsData.shapes.first)
      ..setIcon(AssetsData.icons.first)
      ..selectLayer(DesignLayer.shape);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey(DesignLayer.shape)),
      const Offset(40, 30),
    );
    await tester.pumpAndSettle();

    final shape = design.positionOf(DesignLayer.shape).value.getTranslation();
    expect(shape.x, greaterThan(10));
    expect(design.positionOf(DesignLayer.icon).value, Matrix4.identity());
  });

  testWidgets('saving keeps the design and allows more edits', (tester) async {
    await useFlatProducts(tester);
    await app.open(tester, const HomeScreen(), userName: 'Sara');
    await tester.tap(find.byTooltip('New design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baby T-shirt'));
    await tester.pumpAndSettle();
    designOf(tester).setShape(AssetsData.shapes.first);
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      for (var i = 0; i < 100 && app.storage.designs.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(app.storage.designs['user:Sara'], hasLength(1));
    expect(find.byType(SavedDesignScreen), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.byType(DesignScreen), findsOneWidget);
    expect(designOf(tester).shape, isNotNull);
  });

  testWidgets('leaving asks before unsaved work is lost', (tester) async {
    await useFlatProducts(tester);
    await app.open(tester, const ProductScreen());
    await tester.tap(find.text('Baby T-shirt'));
    await tester.pumpAndSettle();
    designOf(tester).setShape(AssetsData.shapes.first);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byType(DesignScreen), findsOneWidget);
    expect(designOf(tester).shape, isNotNull);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductScreen), findsOneWidget);
  });

  test('moving something counts as unsaved work', () {
    final design = DesignModel()..setShape(AssetsData.shapes.first);
    expect(design.hasUnsavedWork, isTrue);
    design.markSaved();
    expect(design.hasUnsavedWork, isFalse);
    design.positionOf(DesignLayer.shape).value =
        Matrix4.translationValues(5, 5, 0);
    expect(design.hasUnsavedWork, isTrue);
    design.clear();
    expect(design.hasUnsavedWork, isFalse);
  });

  testWidgets('a saved design can be deleted from Home', (tester) async {
    app.storage.designs['user:Sara'] = [
      SavedDesign(id: '1', image: testPicture),
    ];
    await app.open(tester, const HomeScreen(), userName: 'Sara');
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(app.storage.designs['user:Sara'], isEmpty);
    expect(find.text('My designs'), findsNothing);
  });

  testWidgets('AI tool explains a missing server', (tester) async {
    await app.open(
      tester,
      const DesignScreen(),
      aiService: AiService(baseUrl: '', client: app.server.client),
    );
    await tester.tap(find.text('AI'));
    await tester.pumpAndSettle();
    // Nobody describes a picture for nothing.
    expect(find.byType(TextField), findsNothing);
    expect(
        find.textContaining('AI images are not set up yet.'), findsOneWidget);
    expect(app.server.requests, isEmpty);
  });

  test('a different product starts a fresh design', () {
    final design = DesignModel()
      ..setShape(AssetsData.shapes.first)
      ..setProductColor(Colors.green);
    design.positionOf(DesignLayer.shape).value =
        Matrix4.translationValues(5, 5, 0);

    design.startWith(design.product);
    expect(design.shape, isNotNull);

    design.startWith(Catalog.current.products.last);
    expect(design.layers, isEmpty);
    expect(design.productColor, isNull);
    expect(design.positionOf(DesignLayer.shape).value, Matrix4.identity());
  });

  test('photo and AI image keep separate positions', () {
    final design = DesignModel();
    expect(
      design.positionOf(DesignLayer.photo),
      isNot(same(design.positionOf(DesignLayer.aiImage))),
    );
  });

  test('each user sees only their own designs', () async {
    final saved = SavedDesignsModel(MemoryDesignStorage());
    await saved.showDesignsOf('Sara');
    await saved.add(testPicture);
    await saved.showDesignsOf(null);
    expect(saved.designs, isEmpty);
    await saved.showDesignsOf('Sara');
    expect(saved.designs, hasLength(1));
  });

  test('a design that is only a picture gets the name of its product',
      () async {
    final saved = SavedDesignsModel(MemoryDesignStorage());
    await saved.showDesignsOf(null);
    await saved.add(testPicture, name: 'Baby Bodysuit');
    expect(saved.designs.single.name, 'Baby Bodysuit');
  });

  test('a design that cannot be stored is still shown', () async {
    final saved = SavedDesignsModel(MemoryDesignStorage()..isFull = true);
    await saved.showDesignsOf(null);
    expect(await saved.add(testPicture), isFalse);
    expect(saved.designs, hasLength(1));
  });
}
