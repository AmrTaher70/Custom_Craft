import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:custom_craft/features/product/product_grid.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/catalog/catalog_files.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/export_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

import '../helpers.dart';

void main() {
  group('The catalog of the app', () => _checkCatalog(() => Catalog.current));

  test('no size has invented measurements', () {
    // Remove this when real products have been measured.
    for (final product in Catalog.current.products) {
      for (final style in product.styles) {
        expect(style.measurements, isEmpty, reason: product.id);
      }
    }
  });

  group('a catalog with a mistake is refused:', () {
    final mistakes = <String, void Function(Map<String, dynamic>)>{
      'made for a newer app': (json) => json['schema'] = 99,
      'unknown fabric': (json) => _product(json)['fabrics'] = ['silk'],
      'unknown category': (json) => _product(json)['category'] = 'hats',
      'unknown side': (json) => _product(json)['sides'] = ['top'],
      'no color': (json) => _product(json)['colors'] = <String>[],
      'two with one id': (json) => _product(json)['id'] = 'hoodie',
      'a missing product on Home': (json) => json['featured'] = 'mug',
    };
    for (final MapEntry(key: name, value: change) in mistakes.entries) {
      test(name, () async {
        final json = await _ownCatalog();
        Catalog.fromJson(json); // It is fine without the mistake.
        change(json);
        expect(() => Catalog.fromJson(json), throwsA(anything));
      });
    }
  });

  group('With a server,', () {
    late _Server server;
    setUp(() async => server = await _Server.start());
    tearDown(() => server.stop());

    test('a new product arrives with its files, and works offline later',
        () async {
      await server.addProduct();
      await server.openApp();
      expect(Catalog.current.find('scarf'), isNull, reason: 'not here yet');
      await server.settled;

      final scarf = Catalog.current.product('scarf');
      expect(scarf.sides, [ProductSide.front, ProductSide.back]);
      expect(scarf.export.height, 1024);
      expect(scarf.sizes, isEmpty);
      final style = scarf.styles.single;
      await Catalog.current.garment(style);
      await CatalogFiles.shared.load(style.picture);
      expect(server.asked, contains('/shop/${style.model}'));
      // What came with the app is not downloaded.
      await Catalog.current.ink(scarf.fabrics.single);
      expect(server.asked, hasLength(3));

      server.isOffline = true;
      await server.openApp();
      expect(Catalog.current.product('scarf').name, 'Scarf');
      await Catalog.current.garment(Catalog.current.product('scarf').style(''));
    });

    test('a broken catalog changes nothing', () async {
      server.files[Catalog.path] = utf8.encode('{"schema": 1}');
      await server.openApp();
      await server.settled;
      expect(Catalog.current.products, hasLength(9));
      await server.openApp();
      expect(Catalog.current.products, hasLength(9));
    });

    test('products that are taken away stay for old designs', () async {
      final json = await _ownCatalog();
      (json['products'] as List)
        ..removeWhere((product) => (product as Map)['id'] == 'sweatshirt')
        ..forEach((product) {
          if ((product as Map)['id'] == 'tshirt') product['hidden'] = true;
        });
      server.files[Catalog.path] = utf8.encode(jsonEncode(json));
      await server.openApp();
      await server.settled;
      final offered = [for (final p in Catalog.current.offered) p.id];
      expect(offered, isNot(anyOf(contains('tshirt'), contains('sweatshirt'))));
      expect(Catalog.current.product('sweatshirt').is3D, isTrue);
      expect(Catalog.current.product('tshirt').is3D, isTrue);
    });

    test('a path that leads elsewhere is not followed', () async {
      await server.openApp();
      await server.settled;
      for (final path in [
        'https://example.com/a.glb',
        '//example.com/a.glb',
        'assets/../../secret.glb',
      ]) {
        await expectLater(
          CatalogFiles.shared.download(path),
          throwsFormatException,
        );
      }
      expect(server.asked, hasLength(1));
    });

    testWidgets('the list shows a new product as soon as it is there',
        (tester) async {
      await tester.runAsync(() async {
        await server.addProduct();
        await server.openApp();
      });
      await TestApp().open(tester, const ProductScreen());
      await tester.runAsync(() => server.settled);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ProductGrid),
          matching: find.text('Scarf'),
        ),
        findsOneWidget,
      );
    });
  });

  test('an address without encryption is not used', () {
    expect(CatalogFiles(server: 'http://example.com/').hasServer, isFalse);
    expect(CatalogFiles(server: '').hasServer, isFalse);
  });
}

Future<Map<String, dynamic>> _ownCatalog() async =>
    jsonDecode(await rootBundle.loadString(Catalog.path))
        as Map<String, dynamic>;

Map<String, dynamic> _product(Map<String, dynamic> json) =>
    (json['products'] as List).first as Map<String, dynamic>;

/// What every product has to fulfil. Run this after adding one.
void _checkCatalog(Catalog Function() read) {
  for (final product in read().products) {
    test(product.id, () async {
      final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
          .listAssets()
          .toSet();
      void exists(String path) => expect(assets, contains(path));

      exists(product.picture);
      for (final (picture, _)
          in product.photos?.sides ?? const <(String, int)>[]) {
        exists(picture);
      }
      expect(product.is3D || product.photos != null, isTrue);
      expect(product.colors.toSet(), hasLength(product.colors.length));
      expect(product.sides, isNotEmpty);
      expect(product.sides, containsAll(product.export.sides));
      expect(ExportSheet.heights, contains(product.export.height));
      expect(
        {for (final style in product.styles) style.id},
        hasLength(product.styles.length),
      );
      for (final fabric in product.fabrics) {
        exists(fabric.normalMap);
        exists(fabric.printMap);
      }
      for (final style in product.styles) {
        exists(style.picture);
        exists(style.entrancePicture);
        exists(style.model);
        final bytes = await rootBundle.load(style.model);
        expect(bytes.lengthInBytes, lessThan(3 * 1024 * 1024));
        final garment = await read().garment(style);
        // In metres, and in the middle.
        expect((garment.max - garment.min).length, inInclusiveRange(0.05, 2));
        expect((garment.max + garment.min).y.abs(), lessThan(0.05));
        expect(garment.printableParts, isNotEmpty);
        for (final part in garment.printableParts) {
          expect(part.texCoords!.every((v) => v > 0 && v < 1), isTrue);
        }
        expect(
          garment.parts.fold(0, (n, part) => n + part.indices.length ~/ 3),
          lessThanOrEqualTo(30000),
          reason: 'triangles of ${style.model}',
        );
        expect(
          (garment.max - garment.min).distanceTo(style.extent),
          lessThan(0.002),
          reason: 'extent of ${style.model} is ${garment.max - garment.min}',
        );
        for (final MapEntry(:key, :value) in style.overlays.entries) {
          expect(garment.partIndexOf(key), isNonNegative, reason: key);
          expect(garment.partIndexOf(value), isNonNegative, reason: value);
        }
        // New prints need cloth at the place where they go.
        // Not on the back of a phone cover, which is its inside.
        for (final side in [ProductSide.front, ProductSide.back]
            .where(product.export.sides.contains)) {
          expect(
            garment.raycast(
              StudioView(
                StudioCamera(yaw: side.yaw),
                const ui.Size.square(400),
                garment.min,
                garment.max,
              ).rayTo(
                Vector3(
                  side == ProductSide.front ? style.chestSide : 0,
                  style.chestHeight,
                  0,
                ),
              ),
            ),
            isNotNull,
            reason: 'chestHeight of ${style.id}, ${side.label}',
          );
        }
        for (final sizes in style.measurements.keys) {
          expect(product.sizes, contains(sizes));
        }
      }
    });
  }
}

/// Offers a catalog at https://example.com/shop/.
class _Server {
  _Server._(this._folder);

  static Future<_Server> start() async =>
      _Server._(await Directory.systemTemp.createTemp('catalog'));

  final Directory _folder;
  final Map<String, List<int>> files = {};
  final List<String> asked = [];
  bool isOffline = false;

  late final _client = MockClient((request) async {
    if (isOffline) throw http.ClientException('offline');
    asked.add(request.url.path);
    final file = files[request.url.path.replaceFirst('/shop/', '')];
    return file == null
        ? http.Response('', 404)
        : http.Response.bytes(file, 200);
  });

  /// A product that the app has never heard of, with files of its own.
  Future<void> addProduct() async {
    final json = await _ownCatalog();
    (json['products'] as List).add({
      'id': 'scarf',
      'name': 'Scarf',
      'category': 'accessories',
      'fabrics': ['fleece'],
      'colors': [colorToHex(const Color(0xffE44453))],
      'sides': ['front', 'back'],
      'export': {'height': 1024},
      'styles': [
        {
          'id': 'plain',
          'name': 'Plain',
          'note': 'Soft and warm',
          'model': 'assets/models/scarf.glb',
          'modelVersion': 1,
          'extent': [0.715, 0.699, 0.337],
          'picture': 'assets/images/products/scarf.webp',
        },
      ],
    });
    Future<List<int>> copyOf(String path) async =>
        Uint8List.sublistView(await rootBundle.load(path));
    files.addAll({
      Catalog.path: utf8.encode(jsonEncode(json)),
      'assets/models/scarf.glb': await copyOf('assets/models/tshirt.glb'),
      'assets/images/products/scarf.webp':
          await copyOf('assets/images/products/tshirt.webp'),
    });
  }

  /// As if the app was closed and opened again.
  Future<void> openApp() async {
    await Hive.close();
    Catalog.reset();
    CatalogFiles.shared = CatalogFiles(
      server: 'https://example.com/shop/',
      client: _client,
      folder: _folder.path,
    );
    await Catalog.shared();
  }

  /// When the answers of the server have been dealt with.
  Future<void> get settled =>
      Future<void>.delayed(const Duration(milliseconds: 200));

  Future<void> stop() async {
    await Hive.close();
    CatalogFiles.shared = CatalogFiles();
    Catalog.reset();
    await Catalog.shared();
    await _folder.delete(recursive: true);
  }
}
