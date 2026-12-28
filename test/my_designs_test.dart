import 'package:custom_craft/features/home/design_card.dart';
import 'package:custom_craft/features/home/my_designs_screen.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'helpers.dart';

void main() {
  late TestApp app;
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    app = TestApp();
  });

  SavedDesign design(int day, String name, String product, {String? folder}) =>
      SavedDesign(
        id: '$day',
        image: testPicture,
        givenName: name,
        folder: folder,
        project: DesignDocument(
          id: '$day',
          name: product,
          createdAt: DateTime(2025, 1, 20 - day),
          updatedAt: DateTime(2025, 2, day),
          productId: product,
          modelVersion: 1,
          color: Colors.black,
          fabric: 'cotton',
        ),
      );

  Future<void> open(WidgetTester tester) async {
    app.storage.designs['guest'] = [
      design(1, 'Zebra', 'tshirt'),
      design(2, 'Beach', 'hoodie', folder: 'Summer'),
      design(3, 'Mountain', 'tshirt'),
    ];
    // Tall enough for all of them.
    await app.open(
      tester,
      const MyDesignsScreen(),
      size: const Size(390, 1100),
    );
  }

  List<String> shown(WidgetTester tester) => [
        for (final card in tester.widgetList<DesignCard>(
          find.byType(DesignCard),
        ))
          card.design.name,
      ];

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String name, String action) async {
    await tap(
      tester,
      find.descendant(
        of: find.widgetWithText(DesignCard, name),
        matching: find.byTooltip('More'),
      ),
    );
    await tap(tester, find.text(action));
  }

  testWidgets('designs are searched, filtered and sorted', (tester) async {
    await open(tester);
    expect(shown(tester), ['Mountain', 'Beach', 'Zebra']);
    await tap(tester, find.byTooltip('Sort'));
    await tap(tester, find.text('Name'));
    expect(shown(tester), ['Beach', 'Mountain', 'Zebra']);

    await tap(tester, find.byTooltip('Filter'));
    await tap(tester, find.text('T-Shirt').last);
    expect(shown(tester), ['Mountain', 'Zebra']);
    await tester.enterText(find.byType(TextField), 'zeb');
    await tester.pumpAndSettle();
    expect(shown(tester), ['Zebra']);
    await tester.enterText(find.byType(TextField), 'beach');
    await tester.pumpAndSettle();
    expect(find.text('Nothing found'), findsOneWidget);
    await tap(tester, find.byTooltip('Filter: T-Shirt'));
    await tap(tester, find.text('All products'));
    expect(shown(tester), ['Beach']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('designs are renamed, copied and deleted', (tester) async {
    await open(tester);
    await choose(tester, 'Zebra', 'Rename');
    await tester.enterText(find.byType(TextField).last, 'Horse');
    await tap(tester, find.text('Rename'));
    expect(shown(tester), ['Mountain', 'Beach', 'Horse']);

    await choose(tester, 'Horse', 'Duplicate');
    expect(shown(tester), ['Horse copy', 'Mountain', 'Beach', 'Horse']);
    final stored = app.storage.designs['guest']!;
    expect({for (final design in stored) design.project!.id}, hasLength(4));

    await choose(tester, 'Horse', 'Delete');
    await tap(tester, find.text('Delete'));
    expect(shown(tester), ['Horse copy', 'Mountain', 'Beach']);
  });

  testWidgets('folders are made, filled, renamed and deleted', (tester) async {
    await open(tester);
    await choose(tester, 'Zebra', 'Move to folder');
    await tap(tester, find.text('New folder').last);
    await tester.enterText(find.byType(TextField).last, 'Animals');
    await tap(tester, find.text('Create'));
    await tap(tester, find.text('Animals'));
    expect(shown(tester), ['Zebra']);

    await tap(tester, find.byTooltip('Rename folder'));
    await tester.enterText(find.byType(TextField).last, 'Zoo');
    await tap(tester, find.text('Rename'));
    expect(shown(tester), ['Zebra']);
    expect(app.storage.folders['guest'], ['Summer', 'Zoo']);

    await tap(tester, find.byTooltip('Delete folder'));
    await tap(tester, find.text('Delete'));
    expect(shown(tester), hasLength(3));
    expect(app.storage.folders['guest'], ['Summer']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the gallery fits small and wide screens', (tester) async {
    await open(tester);
    for (final size in const [Size(320, 568), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test('a new version keeps the name, folder and picture', () async {
    final storage = MemoryDesignStorage();
    storage.designs['guest'] = [design(2, 'Beach', 'hoodie', folder: 'Summer')];
    final saved = SavedDesignsModel(storage);
    await saved.showDesignsOf(null);
    final project = saved.designs.single.project!;
    await saved.add(null, project: project.copyWith(color: Colors.red));
    final now = saved.designs.single;
    expect((now.name, now.folder), ('Beach', 'Summer'));
    expect(now.image, testPicture);
    expect(now.project!.color, Colors.red);
    expect(saved.folders, ['Summer']);
  });
}
