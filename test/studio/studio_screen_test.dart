import 'dart:async';

import 'package:custom_craft/features/design/design_screen.dart';
import 'package:custom_craft/features/home/design_card.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/product/entrance_picture.dart';
import 'package:custom_craft/features/product/product_page.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:custom_craft/studio/ui/studio_viewport.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';

void main() {
  late TestApp app;
  setUp(() => app = TestApp());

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
    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await waitFor(tester, () => isShown(find.byType(GridView)));
    await tester.tap(find.byTooltip('Circle'));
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
      for (final tool in [
        ...['AI', 'Text', 'Color', 'Product', 'Library', 'Draw', 'QR'],
        ...['Adjust', 'Layers'],
      ]) {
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

  Future<void> openPart(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  studioTest('effects are switched on and off', (tester) async {
    await openStudio(tester);
    await addShape(tester);
    await openPart(tester, find.text('Adjust'));
    Effects effects() => modelOf(tester).selected!.effects;

    await openPart(tester, find.text('Flip left to right'));
    expect(effects().flipX, isTrue);
    await openPart(tester, find.text('Flat print'));
    expect(modelOf(tester).selected!.print, PrintLook.flat);

    expect(find.text('Photo'), findsNothing);
    await openPart(tester, find.text('Effects'));
    for (final name in ['Border', 'Shadow', 'Gradient']) {
      await openPart(tester, find.text(name));
    }
    expect(effects().toJson().keys, [
      'gradient',
      'flipX',
      'border',
      'shadow',
    ]);
    await openPart(tester, find.text('Border'));
    expect(effects().border, isNull);

    final width = modelOf(tester).selected!.width;
    await openPart(tester, find.text('Pattern'));
    await openPart(tester, find.text('Repeat as a pattern'));
    expect(effects().repeat!.columns, 3);
    expect(modelOf(tester).selected!.width, closeTo(width * 3.4, 0.001));
    expect(tester.takeException(), isNull);
  });

  studioTest('layers are hidden, locked, renamed, grouped and sorted',
      (tester) async {
    await openStudio(tester);
    final first = await addShape(tester);
    final second = await addShape(tester);
    final model = modelOf(tester);
    await openPart(tester, find.text('Layers'));

    // The topmost comes first.
    await openPart(tester, find.byTooltip('Hide').first);
    expect(model.design.elements.last.visible, isFalse);
    await openPart(tester, find.byTooltip('Show'));
    await openPart(tester, find.byTooltip('Lock').last);
    expect(model.design.elements.first.locked, isTrue);
    await openPart(tester, find.byTooltip('Unlock'));

    await openPart(tester, find.byTooltip('More for Circle').first);
    await openPart(tester, find.text('Rename'));
    await tester.enterText(find.byType(TextField), 'Sun');
    await openPart(tester, find.widgetWithText(TextButton, 'Rename'));
    expect(model.design.elements.last.name, 'Sun');

    await openPart(tester, find.text('Group'));
    await openPart(tester, find.byType(Checkbox).first);
    await openPart(tester, find.byType(Checkbox).last);
    await openPart(tester, find.text('Group 2'));
    expect(model.selection, hasLength(2));

    final handle = find.byIcon(Icons.drag_handle).first;
    final drag = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 5; i++) {
      await drag.moveBy(const Offset(0, 16));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      [for (final element in model.design.elements) element.id],
      [second.id, first.id],
    );
  });

  studioTest('a group moves together, a locked element stays', (tester) async {
    await openStudio(tester);
    final first = await addShape(tester);
    final model = modelOf(tester);
    model.duplicate([first], [first.anchor]);
    model.group({for (final element in model.design.elements) element.id});
    await tester.pump();
    final at = placeOf(tester, first);
    await tester.dragFrom(at, const Offset(20, 60));
    await tester.pump();
    for (final element in model.design.elements) {
      expect(
        element.anchor.position.y,
        lessThan(first.anchor.position.y - 0.06),
      );
    }

    model.updateAll([
      for (final element in model.design.elements)
        element.copyWith(locked: true),
    ]);
    await tester.pump();
    final before = model.design.elements.first.anchor.position;
    await tester.dragFrom(at + const Offset(20, 60), const Offset(0, -60));
    await tester.pump();
    expect(model.design.elements.first.anchor.position, before);
  });

  studioTest('a drawing and a QR code can be added and changed',
      (tester) async {
    await openStudio(tester);
    final model = modelOf(tester);
    Finder page() => find.bySemanticsLabel('Drawing page');
    await openPart(tester, find.text('Draw'));
    await tester.dragFrom(
      tester.getCenter(page()),
      const Offset(80, 40),
    );
    await tester.pump();
    await openPart(tester, find.text('Done'));
    final drawing = model.selected!;
    expect((drawing.content as DrawingContent).strokes, hasLength(1));

    // A second line does not move or resize the first one.
    await openPart(tester, find.text('Edit'));
    await tester.dragFrom(
      tester.getCenter(page()),
      const Offset(-80, -40),
    );
    await tester.pump();
    await openPart(tester, find.text('Done'));
    final longer = model.selected!;
    expect((longer.content as DrawingContent).strokes, hasLength(2));
    expect(longer.width, greaterThan(drawing.width * 1.2));

    await openPart(tester, find.text('QR'));
    await tester.enterText(find.byType(TextField), 'https://example.com');
    await tester.pump();
    await openPart(tester, find.text('Done'));
    expect(model.selected!.content, isA<QrContent>());
    expect(tester.takeException(), isNull);
  });

  studioTest('colors are typed and kept', (tester) async {
    await openStudio(tester);
    await openPart(tester, find.text('Color'));
    await openPart(tester, find.bySemanticsLabel('Pick Any color'));
    await tester.enterText(find.widgetWithText(TextField, 'HEX'), '#12ab34');
    await tester.pump();
    expect(modelOf(tester).design.color, const Color(0xff12AB34));
    await openPart(tester, find.byTooltip('Save this color'));
    expect(find.text('Saved'), findsOneWidget);
    await openPart(tester, find.text('Mixer'));
    await openPart(tester, find.text('Photo'));
    expect(tester.takeException(), isNull);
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

  studioTest('options work while the model is still loading', (tester) async {
    final gate = Completer<void>();
    app.rendererUntil = gate.future;
    await app.open(tester, const ProductPage(studioId: 'tshirt'));
    await waitFor(tester, () => isShown(find.text('Oversized')));
    expect(find.byType(EntrancePicture), findsOneWidget);
    expect(find.byType(StudioViewport), findsNothing);
    await tester.tap(find.text('Oversized'));
    await tester.pump();
    gate.complete();
    await waitFor(tester, () => isShown(find.byType(StudioViewport)));
    await waitFor(tester, () => app.renderer.prints > 2);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(EntrancePicture), findsNothing);
    final catalog = (await tester.runAsync(Catalog.shared))!;
    final oversized = catalog.product('tshirt').style('oversized');
    expect(
      (app.renderer.garment.max - app.renderer.garment.min)
          .distanceTo(oversized.extent),
      lessThan(0.002),
    );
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

  studioTest('work that could not be stored is not lost without asking',
      (tester) async {
    app.storage.isFull = true;
    await app.open(tester, const HomeScreen());
    await tester.tap(find.byTooltip('New design'));
    await tester.pumpAndSettle();
    await startDesigning(tester, 'T-Shirt');
    final element = await addShape(tester);
    await tester.tap(find.byTooltip('Close'));
    await waitFor(tester, () => !isShown(find.byType(StudioScreen)));
    expect(find.textContaining('could not be stored'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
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

  /// Until changes are stored by themselves.
  Future<void> rest(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
  }

  List<SavedDesign> stored() => app.storage.designs['guest'] ?? const [];

  studioTest('changes are stored without the Save button', (tester) async {
    await openStudio(tester);
    await rest(tester);
    expect(stored(), isEmpty, reason: 'nothing was made yet');
    expect(find.text('Saved'), findsNothing);

    final element = await addShape(tester);
    modelOf(tester).update(element.copyWith(opacity: 0.5));
    await tester.pump();
    expect(find.text('Saving…'), findsOneWidget);
    await rest(tester);
    expect(stored().single.project!.elements, hasLength(1));
    expect(stored().single.image, isNull);
    expect(find.text('Saved'), findsOneWidget);

    // A picture follows after a break.
    await tester.pump(const Duration(seconds: 6));
    await waitFor(tester, () => stored().single.image != null);
  });

  studioTest('leaving stores the last change with a picture', (tester) async {
    await openStudio(tester);
    final element = await addShape(tester);
    modelOf(tester).update(element.copyWith(width: 0.25));
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await waitFor(tester, () => !isShown(find.byType(StudioScreen)));
    expect(stored().single.image, isNotNull);
    expect(stored().single.project!.elements.single.width, 0.25);
  });

  studioTest('undo, redo and the history bring designs back', (tester) async {
    await openStudio(tester);
    final model = modelOf(tester);
    IconButton button(String tooltip) => tester.widget(
          find.ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(IconButton),
          ),
        );
    expect(button('Undo').onPressed, isNull);

    await addShape(tester);
    // One drag is one step.
    await tester.timedDragFrom(
      placeOf(tester, model.selected!),
      const Offset(30, 50),
      const Duration(milliseconds: 900),
    );
    await tester.pump();
    final moved = model.selected!.anchor.position;
    expect(
      [for (final step in model.history.steps) step.label],
      ['Start', 'Add Circle', 'Move Circle'],
    );

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(model.selected!.anchor.position, isNot(moved));
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(model.design.elements, isEmpty);
    expect(button('Undo').onPressed, isNull);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(model.design.elements, hasLength(1));

    await openPart(tester, find.byTooltip('History'));
    await tester.tap(find.text('Move Circle'));
    await tester.pump();
    expect(model.design.elements.single.anchor.position, moved);
    expect(button('Redo').onPressed, isNull);
  });

  studioTest('undo brings back the cut of the product', (tester) async {
    await openStudio(tester);
    final model = modelOf(tester);
    final element = await addShape(tester);
    final before = model.design.style;
    final cut = app.renderer.garment;
    await openPart(tester, find.text('Product'));
    await openPart(tester, find.text('Oversized'));
    await waitFor(tester, () => app.renderer.garment != cut);
    expect(model.design.style, isNot(before));
    await tester.tap(find.byTooltip('Close').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byTooltip('Undo'));
    await waitFor(tester, () => app.renderer.garment == cut);
    expect(model.design.style, before);
    expect(
      model.design.elements.single.anchor.position,
      element.anchor.position,
    );
  });

  studioTest('pictures of the chosen sides are exported', (tester) async {
    await openStudio(tester);
    await addShape(tester);
    Future<void> export(String button) async {
      await openPart(tester, find.byTooltip('Export pictures'));
      await openPart(tester, find.text('Normal'));
      await tester.tap(find.text(button));
      await tester.pump();
      await waitFor(tester, () => !isShown(find.text('Export pictures')));
    }

    await export('Save 2 pictures');
    expect(app.saver.pictures.keys, ['t-shirt-front', 't-shirt-back']);

    await openPart(tester, find.byTooltip('Export pictures'));
    await openPart(tester, find.text('My view'));
    await openPart(tester, find.text('Studio'));
    await openPart(tester, find.text('All sides in one picture'));
    await tester.tap(find.text('Save picture'));
    await waitFor(tester, () => app.saver.pictures.length == 3);
    expect(app.saver.pictures.keys.last, 't-shirt-all-sides');

    app.saver.isAllowed = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    await export('Save 2 pictures');
    expect(find.textContaining('Allow Custom Craft'), findsOneWidget);
  });
}
