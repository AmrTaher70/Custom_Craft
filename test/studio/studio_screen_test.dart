import 'package:custom_craft/features/design/design_screen.dart';
import 'package:custom_craft/features/home/design_card.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/product/product_page.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:custom_craft/studio/ui/studio_viewport.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';

void main() {
  late TestApp app;
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    app = TestApp();
  });

  // It remembers loads of an earlier test, which never finish in the next one.
  tearDown(rootBundle.clear);

  StudioModel modelOf(WidgetTester tester) =>
      tester.element(find.byType(MaterialApp)).read<StudioModel>();

  /// Loading and painting really take time, which tests normally skip.
  Future<void> waitFor(WidgetTester tester, bool Function() isDone) async {
    for (var i = 0; i < 200 && !isDone(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(isDone(), isTrue);
  }

  /// Closes the app after the test and lets pictures finish loading.
  void studioTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    });
  }

  bool isShown(Finder finder) => finder.evaluate().isNotEmpty;

  /// From a list of products, through the product's page, to the studio.
  Future<void> startDesigning(WidgetTester tester, String product) async {
    await tester.tap(find.text(product));
    await tester.pump();
    await waitFor(tester, () => isShown(find.text('Start designing')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Start designing'));
    await tester.pump();
    await waitFor(
      tester,
      () =>
          !isShown(find.byType(ProductPage)) &&
          isShown(find.byType(StudioViewport)),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> openStudio(WidgetTester tester, {Size? size}) async {
    await app.open(
      tester,
      const ProductScreen(),
      size: size ?? const Size(390, 844),
    );
    await startDesigning(tester, 'T-Shirt');
  }

  Offset middle(WidgetTester tester) =>
      tester.getCenter(find.byType(StudioViewport));

  /// Where the middle of [element] is on the screen.
  Offset placeOf(WidgetTester tester, DesignElement element) {
    final area = tester.getRect(find.byType(StudioViewport));
    final FakeRenderer(:camera, :garment) = app.renderer;
    final view = StudioView(camera, area.size, garment.min, garment.max);
    return area.topLeft + view.project(element.anchor.position)!;
  }

  Future<DesignElement> addShape(WidgetTester tester) async {
    await tester.tap(find.text('Shapes'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(
      find
          .descendant(
            of: find.byType(GridView),
            matching: find.byType(GestureDetector),
          )
          .first,
    );
    await tester.pump();
    final prints = app.renderer.prints;
    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await waitFor(tester, () => app.renderer.prints > prints);
    return modelOf(tester).selected!;
  }

  for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 800)]) {
    studioTest('the studio fits ${size.width}x${size.height}', (tester) async {
      await openStudio(tester, size: size);
      await addShape(tester);
      expect(tester.takeException(), isNull);
      for (final tool in ['AI', 'Text', 'Color', 'Product', 'Icons']) {
        await tester.tap(find.text(tool));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: tool);
        await tester.tap(find.byTooltip('Close').last);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }

  studioTest('dragging beside an element turns the product', (tester) async {
    await openStudio(tester);
    final element = await addShape(tester);
    await tester.dragFrom(
      middle(tester) + const Offset(-60, 120),
      const Offset(-100, 0),
    );
    await tester.pump();
    expect(app.renderer.camera.yaw, greaterThan(0.5));
    expect(
      modelOf(tester).selected!.anchor.position,
      element.anchor.position,
    );
  });

  studioTest('dragging the selected element moves it', (tester) async {
    await openStudio(tester);
    final element = await addShape(tester);
    expect(element.anchor.part, 'front');
    final view = tester.getRect(find.byType(StudioViewport));
    final at = placeOf(tester, element);
    await tester.dragFrom(at, const Offset(30, 50));
    await tester.pump();
    final moved = modelOf(tester).selected!.anchor.position;
    expect(moved.x - element.anchor.position.x, greaterThan(0.03));
    expect(moved.y - element.anchor.position.y, lessThan(-0.06));
    expect(app.renderer.camera.yaw, 0);
    // Taps select and deselect.
    await tester.tapAt(view.topLeft + const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 500));
    expect(modelOf(tester).selected, isNull);
    await tester.tapAt(at + const Offset(30, 50));
    await tester.pump(const Duration(milliseconds: 500));
    expect(modelOf(tester).selected!.id, element.id);
  });

  studioTest('two fingers zoom, and resize the selected element',
      (tester) async {
    await openStudio(tester);
    Future<void> pinch(Offset centre, double from, double to) async {
      final a = await tester.startGesture(centre - Offset(from, 0));
      final b = await tester.startGesture(centre + Offset(from, 0), pointer: 9);
      for (var i = 1; i <= 5; i++) {
        final reach = from + (to - from) * i / 5;
        await a.moveTo(centre - Offset(reach, 0));
        await b.moveTo(centre + Offset(reach, 0));
        await tester.pump();
      }
      await a.up();
      await b.up();
      await tester.pump();
    }

    await pinch(middle(tester), 40, 90);
    expect(app.renderer.camera.zoom, greaterThan(1.4));
    await tester.tap(find.byTooltip('Reset the view'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(app.renderer.camera.zoom, 1);

    final element = await addShape(tester);
    await pinch(placeOf(tester, element), 15, 70);
    expect(modelOf(tester).selected!.width, greaterThan(element.width * 1.3));
    expect(app.renderer.camera.zoom, 1);
  });

  studioTest('view buttons and the mouse wheel move the camera',
      (tester) async {
    await openStudio(tester);
    await tester.tap(find.text('Back'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(app.renderer.camera.yaw.abs(), closeTo(3.14, 0.01));
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: middle(tester),
        scrollDelta: const Offset(0, -100),
      ),
    );
    expect(app.renderer.camera.zoom, greaterThan(1));
    // New elements go where the user looks.
    expect((await addShape(tester)).anchor.part, 'back');
  });

  studioTest('text can be written and changed', (tester) async {
    await openStudio(tester);
    await tester.tap(find.text('Text'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final short = modelOf(tester).selected!;
    expect((short.content as TextContent).text, 'Hi');

    await tester.tap(find.text('Edit'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), 'Hi everyone');
    await tester.tap(find.text('Done'));
    await waitFor(tester, () => modelOf(tester).selected!.name != 'Hi');
    final long = modelOf(tester).selected!;
    expect(long.id, short.id);
    expect(long.width, greaterThan(short.width * 1.5));
  });

  studioTest('a saved design can be edited again from Home', (tester) async {
    await app.open(tester, const HomeScreen());
    await tester.tap(find.byTooltip('New design'));
    await tester.pumpAndSettle();
    await startDesigning(tester, 'T-Shirt');
    final element = await addShape(tester);
    await tester.tap(find.text('Save'));
    await waitFor(tester, () => isShown(find.byType(SavedDesignScreen)));
    expect(app.storage.designs['guest']!.single.project, isNotNull);

    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Close').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(
      find
          .descendant(
            of: find.byType(DesignCard),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Edit'));
    await waitFor(tester, () => isShown(find.byType(StudioViewport)));
    expect(modelOf(tester).design.elements.single.id, element.id);

    // Saving again replaces the design.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Save'));
    await waitFor(tester, () => isShown(find.byType(SavedDesignScreen)));
    expect(app.storage.designs['guest'], hasLength(1));
  });

  studioTest('what is chosen on the product page is in the studio',
      (tester) async {
    await app.open(tester, const ProductScreen());
    await tester.tap(find.text('Hoodie'));
    await tester.pump();
    await waitFor(tester, () => isShown(find.text('Start designing')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final prints = app.renderer.prints;
    await tester.tap(find.text('Zip-up'));
    await waitFor(tester, () => app.renderer.prints > prints);
    expect(find.text('Full zip, two pockets'), findsOneWidget);
    for (final option in ['Cotton', 'L']) {
      await tester.ensureVisible(find.text(option));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(option));
      await tester.pump();
    }
    await tester.tap(find.text('Start designing'));
    await waitFor(
      tester,
      () => !isShown(find.byType(ProductPage)) && isShown(find.text('Save')),
    );
    final design = modelOf(tester).design;
    expect(
      (design.style, design.fabric, design.size),
      ('zip_up', 'cotton', 'L'),
    );
    // The zip does not keep prints off the chest.
    await tester.pump(const Duration(seconds: 1));
    expect((await addShape(tester)).anchor.part, 'front');
  });

  studioTest('prints stay in place when the style changes', (tester) async {
    await openStudio(tester);
    final before = await addShape(tester);
    await tester.tap(find.text('Product'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final garment = app.renderer.garment;
    await tester.tap(find.text('Oversized'));
    await waitFor(tester, () => app.renderer.garment != garment);
    final model = modelOf(tester);
    final after = model.design.elements.single;
    expect(model.design.style, 'oversized');
    expect(after.id, before.id);
    expect(after.width, before.width);
    expect(after.anchor.part, 'front');
    expect(
      after.anchor.position.distanceTo(before.anchor.position),
      lessThan(0.05),
    );
  });

  studioTest('the size guide says that nothing was measured yet',
      (tester) async {
    await openStudio(tester);
    await tester.tap(find.text('Product'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('Size guide'));
    await tester.pump();
    await tester.tap(find.text('Size guide'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('has not been measured'), findsOneWidget);
    expect(find.text('To add'), findsNWidgets(15));
    await waitFor(
      tester,
      () => isShown(find.text('Slim', skipOffstage: false)),
    );
    expect(tester.takeException(), isNull);
  });

  studioTest('work that is not saved is not lost without asking',
      (tester) async {
    await app.open(tester, const HomeScreen());
    await tester.tap(find.byTooltip('New design'));
    await tester.pumpAndSettle();
    await startDesigning(tester, 'T-Shirt');
    final element = await addShape(tester);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not saved yet'), findsOneWidget);

    await tester.tap(find.byTooltip('New design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoodie'));
    await tester.pump();
    await waitFor(tester, () => isShown(find.text('Start designing')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Start designing'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Go back to it'));
    await waitFor(tester, () => isShown(find.text('Save')));
    expect(modelOf(tester).design.elements.single.id, element.id);
  });

  studioTest('Home continues the last design in one tap', (tester) async {
    await app.open(tester, const HomeScreen());
    await tester.tap(find.byTooltip('New design'));
    await tester.pumpAndSettle();
    await startDesigning(tester, 'T-Shirt');
    final element = await addShape(tester);
    await tester.tap(find.text('Save'));
    await waitFor(tester, () => isShown(find.byType(SavedDesignScreen)));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Close').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('just now'), findsWidgets);
    await tester.tap(find.text('Continue your design'));
    await waitFor(tester, () => isShown(find.byType(StudioViewport)));
    expect(modelOf(tester).design.elements.single.id, element.id);
  });

  studioTest('a device without 3D gets the 2D editor', (tester) async {
    app.isRendererBroken = true;
    await app.open(tester, const ProductScreen());
    await tester.tap(find.text('Hoodie'));
    await tester.pump();
    await waitFor(tester, () => isShown(find.text('Use the 2D editor')));
    await tester.tap(find.text('Use the 2D editor'));
    await tester.pumpAndSettle();
    expect(find.byType(DesignScreen), findsOneWidget);
    expect(find.byType(StudioScreen), findsNothing);
  });

  test('the camera takes the short way round', () {
    final camera = StudioCamera.lerp(
      const StudioCamera(yaw: 3),
      const StudioCamera(yaw: -3),
      0.5,
    );
    expect(camera.yaw, closeTo(3.14, 0.01));
  });
}
