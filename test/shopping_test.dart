import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/core/color_names.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/design_look.dart';
import 'package:custom_craft/features/shopping/photo_colors.dart';
import 'package:custom_craft/features/shopping/search_picture.dart';
import 'package:custom_craft/features/shopping/shop_item_card.dart';
import 'package:custom_craft/features/shopping/similar_products_screen.dart';
import 'package:custom_craft/features/shopping/similar_search.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/models/places.dart';
import 'package:custom_craft/services/device_location.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const _egypt = '{"country":"EG","countryName":"Egypt","currency":"EGP",'
    '"city":"Cairo"}';

Map<String, dynamic> _item(int i, {bool isSponsored = false}) => {
      'source': 'shopify',
      'id': '$i',
      'title': 'Tee $i',
      'picture': 'https://cdn.shopify.com/$i.jpg',
      'url': 'https://shop.example/$i?ref=kept',
      'price': 1250,
      'currency': 'EGP',
      'seller': 'Shop ${i % 2}',
      'isAvailable': true,
      'shipsTo': 'EG',
      'shipping': {'price': 98, 'currency': 'EGP'},
      'isSponsored': isSponsored,
    };

class _Device implements DeviceLocation {
  const _Device(this.place);

  final (double, double)? place;

  @override
  Future<(double, double)> find() async =>
      place ?? (throw const LocationException('Not shared.'));
}

void main() {
  late List<Map<String, dynamic>> searches;
  late http.Response Function(Map<String, dynamic>) answer;
  late ShopSearch shops;

  /// What the comparison says of each product. Null leaves it out.
  late bool? Function(String id) isStrong;
  late List<Map<String, dynamic>> comparisons;

  /// Holds the shops' answer back until it is done.
  Completer<void>? gate;

  http.Response page(List<Map<String, dynamic>> items, {String? next}) =>
      http.Response(
        jsonEncode({
          'items': items,
          'next': next,
          'sources': [
            {'id': 'shopify', 'name': 'Shopify shops', 'hasFailed': false},
          ],
          'checkedAt': '2027-01-01T10:00:00.000Z',
        }),
        200,
      );

  setUp(() {
    searches = [];
    comparisons = [];
    isStrong = (_) => true;
    gate = null;
    answer = (_) => page([_item(1), _item(2)]);
    shops = ShopSearch(
      baseUrl: 'https://ai.example',
      client: MockClient((request) async {
        if (request.url.path == '/shop/look') {
          return http.Response(
            '{"subject":"cat","style":"cartoon","colors":"red, pink",'
            '"searches":["red cartoon cat"]}',
            200,
          );
        }
        if (request.url.path == '/shop/compare') {
          final sent = jsonDecode(request.body) as Map<String, dynamic>;
          comparisons.add(sent);
          final ids = [
            for (final product in sent['products'] as List)
              (product as Map)['id'] as String,
          ];
          return http.Response(
            jsonEncode({
              'matches': [
                for (final id in ids)
                  if (isStrong(id) case final isStrong?)
                    {
                      'id': id,
                      // The last product fits best.
                      'fit': 5 + int.parse(id) / 10,
                      'isStrong': isStrong,
                      'colors': 2,
                      'reasons': ['Similar red and pink print'],
                    },
              ],
              'compared': ids.length,
            }),
            200,
          );
        }
        final search = jsonDecode(request.body) as Map<String, dynamic>;
        searches.add(search);
        final reply = answer(search);
        await gate?.future;
        return reply;
      }),
    );
  });

  final design = DesignSubject(
    image: testPicture,
    product: null,
    color: const Color(0xff1F201F),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    bool isInCairo = true,
    Size size = const Size(390, 1700),
  }) =>
      TestApp().open(
        tester,
        SimilarProductsScreen(
          design: DesignSubject(
            image: design.image,
            product: Catalog.current.product('tshirt'),
            color: design.color,
          ),
        ),
        shopSearch: shops,
        prefs: {if (isInCairo) 'place.guest': _egypt},
        size: size,
      );

  Future<void> search(WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.text('Find products'));
    await settle(tester);
  }

  testWidgets('searches for what the design looks like', (tester) async {
    await search(tester);
    expect(
      searches.single,
      allOf([
        // The server makes several searches of the look.
        containsPair('look', containsPair('subject', 'cat')),
        containsPair('product', 't-shirt'),
        containsPair('cloth', 'Black'),
        isNot(contains('words')),
        containsPair('country', 'EG'),
        containsPair('currency', 'EGP'),
        containsPair('kind', ['t-shirt', 'tee']),
        containsPair('shipsHere', true),
        contains('picture'),
      ]),
    );
    expect(jsonEncode(searches.single), isNot(contains('Cairo')));
    expect(find.text('red cartoon cat t-shirt'), findsOneWidget);
    expect(find.text('Tee 1'), findsOneWidget);
    expect(find.text('Similar red and pink print'), findsNWidgets(2));
    expect(find.textContaining('Compared 2 product photos'), findsOneWidget);
    expect(find.text('EGP 1,250'), findsNWidgets(2));
    expect(
        find.textContaining('Delivers to Egypt for EGP 98'), findsNWidgets(2));
    expect(find.textContaining('No paid places'), findsOneWidget);
  });

  testWidgets('names a step only while it runs', (tester) async {
    await TestApp().open(tester, const SizedBox());
    late final Completer<void> photos;
    final search = SimilarSearch(
      shops: shops,
      design: design,
      loadPhotos: (_) => photos.future,
    );
    addTearDown(search.dispose);
    final stages = <SearchStage?>[];
    search.addListener(() {
      if (stages.isEmpty || stages.last != search.stage) {
        stages.add(search.stage);
      }
    });
    final place =
        UserPlace.fromJson(jsonDecode(_egypt) as Map<String, dynamic>);
    await tester.runAsync(() async {
      gate = Completer();
      photos = Completer();
      final done = search.begin(place);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(search.stage, SearchStage.searching);
      expect(search.look!.subject, 'cat');
      expect(search.items, isEmpty);
      gate!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(search.stage, SearchStage.receiving);
      photos.complete();
      await done;
    });
    expect(stages, [...SearchStage.values, null]);
    expect([for (final item in search.items) item.id], ['2', '1']);
  });

  testWidgets('shows only what looks like the design', (tester) async {
    answer = (_) => page([for (var i = 1; i < 5; i++) _item(i)]);
    isStrong = (id) => const {'1': true, '2': false}[id];
    await search(tester);
    expect(find.text('Tee 1'), findsOneWidget);
    expect(find.text('Tee 2'), findsNothing);
    await tester.tap(find.text('Show looser matches'));
    await settle(tester);
    expect(find.text('Tee 2'), findsOneWidget);
    expect(find.textContaining('Loosely related'), findsOneWidget);
    expect(find.text('Tee 3'), findsNothing);
    expect(comparisons, hasLength(1));
  });

  testWidgets('says so when nothing looks like it', (tester) async {
    const none = "We couldn't find strong visual matches right now.";
    isStrong = (_) => null;
    await search(tester);
    expect(find.text(none), findsOneWidget);
    expect(find.textContaining('Tee'), findsNothing);
    await tester.tap(find.text('Broaden the search'));
    await settle(tester);
    expect(searches.last, containsPair('kind', isEmpty));
    expect(find.text(none), findsOneWidget);
    await tester.tap(find.text('Search by words only'));
    await settle(tester);
    expect(searches.last, containsPair('words', 'red cartoon cat'));
    expect(comparisons, hasLength(2));
    expect(find.text('Tee 1'), findsOneWidget);
    expect(find.textContaining('not compared'), findsOneWidget);
  });

  testWidgets('can be cancelled, and leaves late answers', (tester) async {
    gate = Completer();
    await search(tester);
    expect(find.text('Searching stores that deliver to Egypt'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.text('Find products'), findsOneWidget);
    gate!.complete();
    await settle(tester);
    expect(find.text('Find products'), findsOneWidget);
    expect(find.text('Tee 1'), findsNothing);
  });

  testWidgets('offers shops that confirm nothing, and says so', (tester) async {
    answer = (search) => page([
          if (search['shipsHere'] == false)
            {..._item(3, isSponsored: true), 'shipsTo': null},
        ]);
    await search(tester);
    await tester.tap(find.text('Show those too'));
    await settle(tester);
    expect(find.textContaining('Shipping not verified'), findsOneWidget);
    expect(find.text('Sponsored'), findsOneWidget);
    expect(find.textContaining('No paid places'), findsNothing);
    expect(find.text('Filters (1)'), findsOneWidget);
  });

  testWidgets('shows a problem and tries again', (tester) async {
    answer = (_) => http.Response('{"code":"shops_busy"}', 503);
    await search(tester);
    expect(find.textContaining('busy'), findsOneWidget);
    answer = (_) => page([_item(1)]);
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Tee 1'), findsOneWidget);
  });

  testWidgets('loads more, and filters by shop without a new search',
      (tester) async {
    answer = (search) => search['next'] == null
        ? page([for (var i = 0; i < 6; i++) _item(i)], next: 'more')
        : page([_item(5), _item(7)]);
    await search(tester);
    await tester.scrollUntilVisible(
      find.text('Look further'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Look further'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Tee 7'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Tee 5'), findsOneWidget);
    expect(searches.last['next'], 'more');
    final before = searches.length;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 9000));
    await settle(tester);
    await tester.tap(find.textContaining('Filters'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.widgetWithText(FilterChip, 'Shop 1'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Shop 1'));
    await tester.tap(find.text('Show products'));
    await settle(tester);
    expect(find.text('Tee 1'), findsOneWidget);
    expect(find.text('Tee 0'), findsNothing);
    expect(searches.length, before);
  });

  testWidgets('a guest chooses a city, which is remembered', (tester) async {
    await open(tester, isInCairo: false);
    await tester.tap(find.text('Choose where you live'));
    await settle(tester);
    if (find.text('Change country').evaluate().isNotEmpty) {
      await tester.tap(find.text('Change country'));
      await settle(tester);
    }
    await tester.enterText(find.byType(TextField).last, 'egy');
    await settle(tester);
    await tester.tap(find.text('Egypt'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'mansou');
    await settle(tester);
    await tester.tap(find.text('Mansoura'));
    await settle(tester);
    expect(find.text('Mansoura, Egypt'), findsOneWidget);
    expect(searches.single['country'], 'EG');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('place.guest'), contains('Mansoura'));
  });

  testWidgets('finds the city on the device, if that is allowed',
      (tester) async {
    for (final (device, text) in const [
      (_Device((31.21, 29.92)), 'Alexandria, Egypt'),
      (_Device(null), 'Not shared.'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await TestApp().open(
        tester,
        SimilarProductsScreen(design: design),
        shopSearch: shops,
        deviceLocation: device,
        prefs: {'place.guest': _egypt},
      );
      await settle(tester);
      await tester.tap(find.text('Cairo, Egypt'));
      await settle(tester);
      await tester.tap(find.text('Use my location'));
      await settle(tester);
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('the finished design leads to it', (tester) async {
    await TestApp().open(tester, SavedDesignScreen(design: design));
    await tester.tap(find.text('Find similar products'));
    await settle(tester);
    expect(find.byType(SimilarProductsScreen), findsOneWidget);
    expect(find.textContaining('not set up'), findsOneWidget);
    expect(find.text('Google Lens'), findsOneWidget);
  });

  test('each account has its own place, which starts as the guest’s', () async {
    SharedPreferences.setMockInitialValues({'place.guest': _egypt});
    final model = LocationModel();
    await model.showPlaceOf('amr');
    expect(model.place!.city, 'Cairo');
    await model.choose(
      const UserPlace(
        countryCode: 'AE',
        countryName: 'United Arab Emirates',
        currency: 'AED',
        city: 'Dubai',
      ),
    );
    await model.showPlaceOf(null);
    expect(model.place!.city, 'Cairo');
    await model.showPlaceOf('amr');
    expect(model.place!.city, 'Dubai');
  });

  test('knows all countries and the cities of Egypt', () {
    final places = Places.fromJson(
      jsonDecode(File('assets/places/places.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    expect(places.countries.length, greaterThan(240));
    for (final country in places.countries) {
      expect(country.currency, matches(RegExp(r'^[A-Z]{3}$')));
    }
    final egypt = places.country('EG')!;
    expect(egypt.cities.first.name, 'Cairo');
    for (final city in ['Tanta', 'Nasr City', '6th of October City']) {
      expect(egypt.cities.map((c) => c.name), contains(city));
    }
    expect(places.nearest(25.2, 55.3)!.$2.name, 'Dubai');
  });

  test('names colors as shops do', () {
    const names = {
      0xff1F201F: 'Black',
      0xffF4F2EC: 'White',
      0xff8D8F8C: 'Gray',
      0xff1E454E: 'Navy',
      0xff95A6DB: 'Blue',
      0xff698360: 'Green',
      0xffF7C948: 'Yellow',
      0xffF58A2B: 'Orange',
      0xffE44453: 'Red',
      0xffE7C4C8: 'Pink',
      0xffB87193: 'Pink',
      0xffE9E0CF: 'Beige',
      0xffB7A798: 'Beige',
    };
    for (final MapEntry(key: color, value: name) in names.entries) {
      expect(colorName(Color(color)), name, reason: color.toRadixString(16));
    }
  });

  test('writes prices with their currency', () {
    expect(priceText(1234567, 'EGP'), 'EGP 1,234,567');
    expect(priceText(24.5, 'USD'), 'USD 24.50');
  });

  test('the colors of a print are measured without what is see-through', () {
    final pixels = Uint8List.fromList([
      for (var i = 0; i < 60; i++) ...[200, 20, 30, 255],
      for (var i = 0; i < 38; i++) ...[10, 10, 10, 255],
      for (var i = 0; i < 2; i++) ...[0, 255, 0, 255],
      for (var i = 0; i < 500; i++) ...[0, 0, 0, 0],
    ]);
    final colors = inkColors(pixels);
    expect([for (final ink in colors) colorName(ink.color)], ['Red', 'Black']);
    expect(colors.first.share, closeTo(0.6, 0.01));
    expect(inkColors(Uint8List(40)), isEmpty);
  });

  test('a print in other colors is no match, whatever it shows', () {
    const design = [
      InkColor(Color(0xffE2332F), 0.6),
      InkColor(Color(0xffEBE7C5), 0.4),
    ];
    // A black product with a print of two colors in the middle.
    ColorMatch match(Color first, Color second) {
      const side = 100;
      final pixels = Uint8List(side * side * 4);
      for (var y = 0; y < side; y++) {
        for (var x = 0; x < side; x++) {
          final isPrint = x > 35 && x < 65 && y > 30 && y < 60;
          final color = !isPrint
              ? const Color(0xff111111)
              : x < 52
                  ? first
                  : second;
          pixels.setAll((y * side + x) * 4, [
            (color.r * 255).round(),
            (color.g * 255).round(),
            (color.b * 255).round(),
            255,
          ]);
        }
      }
      return matchPixels(design, pixels, side, side);
    }

    final same = match(const Color(0xffD93530), const Color(0xffEFE9CC));
    expect(same.isStrong, isTrue);
    expect(same.reason, 'Similar red and beige colors');
    expect(same.hasCloth(const Color(0xff111111)), isTrue);
    expect(same.hasCloth(Colors.white), isFalse);
    final turquoise = match(const Color(0xff25B7C4), const Color(0xff1A7F9C));
    expect(turquoise.isWrong, isTrue);
    expect(turquoise.reason, isNull);
    final plain = match(const Color(0xff111111), const Color(0xff131313));
    expect(plain.isPossible, isFalse);
  });

  test('the picture for the search is small, white and without margins',
      () async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(400, 300, 200, 400),
      Paint()..color = Colors.red,
    );
    final image = await recorder.endRecording().toImage(1029, 1221);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final small = await searchPicture(png!.buffer.asUint8List());
    final codec = await ui.instantiateImageCodec(small);
    final result = (await codec.getNextFrame()).image;
    expect(result.height, 448);
    expect(result.width, closeTo(236, 4));
    final pixels = (await result.toByteData())!;
    expect(pixels.getUint32(0), 0xffffffff);
  });
}
