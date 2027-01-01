import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/features/printing/print_advice.dart';
import 'package:custom_craft/features/printing/print_files_screen.dart';
import 'package:custom_craft/features/printing/print_shop_screen.dart';
import 'package:custom_craft/features/printing/print_shops_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' show Ray, Vector3;

import 'helpers.dart';

const _cairo = '{"country":"EG","countryName":"Egypt","currency":"EGP",'
    '"city":"Cairo","latitude":30.05,"longitude":31.25}';

PrintShop _shop(
  String name, {
  double latitude = 30.05,
  ClothesHint? clothes,
  List<PrintMethod> methods = const [],
  ConfirmedFacts? confirmed,
}) =>
    PrintShop(
      id: name,
      name: name,
      latitude: latitude,
      longitude: 31.25,
      phones: const ['+20212345678'],
      clothes: clothes,
      namedMethods: methods,
      confirmed: confirmed,
    );

class _Shops implements PrintShopSource {
  _Shops(this.shops);

  List<PrintShop>? shops;
  bool isBroken = false;

  @override
  String get credit => 'The source';
  @override
  Uri get creditUrl => Uri.parse('https://source.example');
  @override
  Future<List<PrintShop>?> shopsIn(String countryCode) async =>
      isBroken ? throw StateError('broken') : shops;
}

DesignDocument _design(
  List<DesignElement> elements, {
  Color color = Colors.white,
  String fabric = 'cotton',
}) =>
    DesignDocument(
      id: '1',
      name: 'T-Shirt',
      createdAt: DateTime(2027),
      updatedAt: DateTime(2027),
      productId: 'tshirt',
      modelVersion: Catalog.current.product('tshirt').styles.first.modelVersion,
      color: color,
      fabric: fabric,
      elements: elements,
    );

DesignElement _element(
  ElementContent content, {
  double width = 0.1,
  Anchor? anchor,
}) =>
    DesignElement(
      id: '$content$width${anchor?.part}',
      name: 'Holiday',
      content: content,
      anchor: anchor ??
          Anchor(
            part: 'front',
            position: Vector3(0, 0, 0.1),
            normal: Vector3(0, 0, 1),
          ),
      width: width,
    );

const _star =
    PictureContent(type: 'shape', asset: 'star', color: Color(0xffff0000));

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  group('the list of a country', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('has real places around Cairo, the closest first', () async {
      final shops = (await OvertureShops().shopsIn('EG'))!;
      expect(shops.length, greaterThan(500));
      expect(shops.map((shop) => shop.id).toSet(), hasLength(shops.length));
      final near = shopsNear(shops, 30.05, 31.25, radius: 10);
      expect(near, isNotEmpty);
      expect(near.every((one) => one.kilometres <= 10), isTrue);
      expect(
        [for (final one in near) one.shop.isRough],
        [
          for (final one in near)
            if (!one.shop.isRough) false,
          for (final one in near)
            if (one.shop.isRough) true,
        ],
      );
      final exact = [
        for (final one in near)
          if (!one.shop.isRough) one.kilometres,
      ];
      expect(exact, [...exact]..sort());
      expect(near.length, lessThan(shopsNear(shops, 30.05, 31.25).length));
    });

    test('claims nothing that no shop has confirmed', () async {
      final shops = (await OvertureShops().shopsIn('EG'))!;
      expect(shops.where((shop) => shop.confirmed != null), isEmpty);
    });

    test('is missing where there is none', () async {
      expect(await OvertureShops().shopsIn('SE'), isNull);
    });
  });

  group('print shops', () {
    final design = DesignSubject(image: testPicture);
    Future<void> open(
      WidgetTester tester,
      _Shops shops, {
      bool isInCairo = true,
    }) =>
        TestApp().open(
          tester,
          PrintShopsScreen(design: design),
          printShops: shops,
          prefs: {if (isInCairo) 'place.guest': _cairo},
          size: const Size(390, 1400),
        );

    testWidgets('are close, and those for clothes come first', (tester) async {
      await open(
        tester,
        _Shops([
          _shop('Papers'),
          _shop('Shirts', latitude: 30.1, clothes: ClothesHint.name),
          _shop('Alexandria', latitude: 31.2),
        ]),
      );
      expect(find.text('Alexandria'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Shirts')).dy,
        lessThan(tester.getTopLeft(find.text('Papers')).dy),
      );
      expect(find.text('5.6 km'), findsOneWidget);
      await tester.ensureVisible(find.text('Whole country'));
      await tester.tap(find.text('Whole country'));
      await tester.pumpAndSettle();
      expect(find.text('Alexandria'), findsOneWidget);
    });

    testWidgets('can be found by way of printing and by name', (tester) async {
      await open(
        tester,
        _Shops([
          _shop('One', methods: [PrintMethod.dtf], clothes: ClothesHint.name),
          _shop('Two'),
        ]),
      );
      final dtf = find.widgetWithText(ChoiceChip, PrintMethod.dtf.label);
      await tester.ensureVisible(dtf);
      await tester.pumpAndSettle();
      await tester.tap(dtf);
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
      expect(find.text('Two'), findsNothing);
      await tester.enterText(find.byType(TextField), 'nobody');
      await tester.pumpAndSettle();
      expect(
          find.text('No print shop like this is known here.'), findsOneWidget);
    });

    testWidgets('need a city', (tester) async {
      await open(tester, _Shops([_shop('One')]), isInCairo: false);
      expect(find.text('Choose your city'), findsOneWidget);
      expect(find.text('One'), findsNothing);
    });

    testWidgets('say when a country has no list', (tester) async {
      await open(tester, _Shops(null));
      expect(
        find.textContaining('no list of print shops for Egypt'),
        findsOneWidget,
      );
    });

    testWidgets('can be loaded again', (tester) async {
      final shops = _Shops([_shop('One')])..isBroken = true;
      await open(tester, shops);
      expect(find.text('One'), findsNothing);
      shops.isBroken = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
    });

    testWidgets('offer WhatsApp only when the shop confirmed it',
        (tester) async {
      Future<void> show(PrintShop shop) => TestApp().open(
            tester,
            PrintShopScreen(
              key: UniqueKey(),
              near: NearbyShop(shop, 2),
              from: 'you',
              design: design,
            ),
            size: const Size(390, 1600),
          );
      await show(_shop('One'));
      expect(find.text('Call +20212345678'), findsOneWidget);
      expect(find.text('Get directions'), findsOneWidget);
      expect(find.textContaining('WhatsApp number'), findsOneWidget);
      expect(find.text('Confirmed by the shop'), findsNothing);
      await show(
        _shop(
          'Two',
          confirmed: ConfirmedFacts(
            on: DateTime(2027),
            methods: const [PrintMethod.screen],
            whatsApp: '+20 100 000',
            price: 'From 50',
          ),
        ),
      );
      expect(find.text('WhatsApp +20 100 000'), findsOneWidget);
      expect(find.text('Price: From 50'), findsOneWidget);
      expect(find.text('Confirmed by the shop'), findsOneWidget);
    });
  });

  group('advice', () {
    Fit fitOf(
      PrintMethod method,
      DesignDocument design, {
      Amount amount = Amount.few,
      String product = 'tshirt',
    }) =>
        adviseOn(design, Catalog.current.product(product), amount)
            .firstWhere((one) => one.method == method)
            .fit;

    testWidgets('follows the design, the fabric and the amount',
        (tester) async {
      await TestApp().open(tester, const SizedBox());
      final photo = _design([_element(const ImageContent('a'), width: 0.3)]);
      final star = _design([_element(_star)]);
      expect(fitOf(PrintMethod.dtf, photo), Fit.good);
      expect(fitOf(PrintMethod.embroidery, photo), Fit.poor);
      expect(fitOf(PrintMethod.screen, photo, amount: Amount.many), Fit.poor);
      expect(fitOf(PrintMethod.screen, star), Fit.poor);
      expect(fitOf(PrintMethod.screen, star, amount: Amount.many), Fit.good);
      expect(fitOf(PrintMethod.embroidery, star), Fit.possible);
      expect(fitOf(PrintMethod.sublimation, star), Fit.poor);
      final polyester = _design([_element(_star)], fabric: 'polyester');
      expect(fitOf(PrintMethod.sublimation, polyester), Fit.good);
      expect(fitOf(PrintMethod.dtg, polyester), Fit.poor);
      expect(
        fitOf(
          PrintMethod.sublimation,
          _design([_element(_star)], color: Colors.black, fabric: 'polyester'),
        ),
        Fit.poor,
      );
    });
  });

  group('print files', () {
    late TestApp app;
    setUp(() => app = TestApp());

    Future<Uint8List> photo() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.red, BlendMode.src);
      final image = await recorder.endRecording().toImage(200, 100);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    }

    Future<void> open(
      WidgetTester tester, {
      bool isPhotoThere = true,
      PrintShop? shop,
    }) async {
      await app.open(tester, const SizedBox());
      final (anchors, bytes) = (await tester.runAsync(() async {
        final garment = await Catalog.current.garment(
          Catalog.current.product('tshirt').styles.first,
        );
        Anchor at(double z) => garment.anchorOn(
              garment.raycast(
                Ray.originDirection(Vector3(0, 0, z * 2), Vector3(0, 0, -z)),
              )!,
            );
        return ((at(1), at(-1)), await photo());
      }))!;
      final document = _design(
        [
          _element(const ImageContent('a'), width: 0.25, anchor: anchors.$1),
          _element(
            const ImageContent('b'),
            width: 0.02,
            anchor: anchors.$2,
          ),
        ],
      );
      await app.open(
        tester,
        PrintFilesScreen(
          key: UniqueKey(),
          shop: shop,
          design: DesignSubject(
            image: testPicture,
            name: 'Beach',
            document: document,
            loadPhotos: () async => {if (isPhotoThere) 'a': bytes, 'b': bytes},
          ),
        ),
        size: const Size(390, 2200),
        // It works with pictures, which takes real time.
        canSettle: false,
      );
      await settle(tester);
    }

    testWidgets('are made for each area, with a sheet', (tester) async {
      await open(tester);
      expect(find.text('Front'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      // 200 pixels on 25 cm.
      expect(find.textContaining('only 20 dots per inch'), findsOneWidget);
      expect(find.textContaining('General-purpose files'), findsOneWidget);
      await tester.tap(find.text('Save 3 files'));
      await settle(tester);
      expect(app.saver.pictures.keys, [
        'beach-front-print',
        'beach-back-print',
        'beach-print-sheet',
      ]);
      final back = (await tester.runAsync(
        () => decodeImageFromList(app.saver.pictures['beach-back-print']!),
      ))!;
      // 2 cm with 300 dots per inch.
      expect(back.width, closeTo(236, 6));
    });

    testWidgets('follow the width that the user enters', (tester) async {
      await open(tester);
      await tester.tap(find.text('Front'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '0');
      await tester.pump();
      expect(find.textContaining('Enter a width'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '5,08');
      await tester.pump();
      await tester.tap(find.text('Save 2 files'));
      await settle(tester);
      final back = (await tester.runAsync(
        () => decodeImageFromList(app.saver.pictures['beach-back-print']!),
      ))!;
      expect(back.width, 600);
    });

    testWidgets('name photos that are gone', (tester) async {
      await open(tester, isPhotoThere: false);
      expect(find.textContaining('no longer on this device'), findsOneWidget);
      expect(find.text('Front'), findsNothing);
      expect(find.text('Back'), findsOneWidget);
    });

    testWidgets('follow what a shop needs', (tester) async {
      await open(
        tester,
        shop: _shop(
          'Best Print',
          confirmed: ConfirmedFacts(
            on: DateTime(2027),
            requirements: const PrintRequirements(maxWidth: 20, bleed: 3),
          ),
        ),
      );
      expect(
        find.text('Best Print prints at most 20 cm wide.'),
        findsOneWidget,
      );
      expect(find.text('Bleed: 3 mm'), findsOneWidget);
      expect(find.textContaining('General-purpose'), findsNothing);
    });
  });

  testWidgets('a finished design offers all next steps', (tester) async {
    await TestApp().open(
      tester,
      SavedDesignScreen(
        design: DesignSubject(image: testPicture, document: _design(const [])),
        onEdit: () {},
        onExport: () {},
      ),
    );
    for (final text in [
      'Edit',
      'Export pictures',
      'Find similar products online',
      'Find printing services near me',
      'Prepare my print files',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });
}
