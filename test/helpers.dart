import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/main.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/services/ai_service.dart';
import 'package:custom_craft/services/picture_saver.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/services/device_location.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A small valid picture (one transparent pixel).
final testPicture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

class MemoryDesignStorage implements DesignStorage {
  final Map<String, List<SavedDesign>> designs = {};
  bool isFull = false;

  @override
  Future<List<SavedDesign>> load(String owner) async => [...?designs[owner]];

  @override
  Future<void> save(
    String owner,
    SavedDesign design, {
    Map<String, Uint8List> photos = const {},
  }) async {
    if (isFull) throw StateError('full');
    (designs[owner] ??= [])
      ..removeWhere((other) => other.id == design.id)
      ..add(design);
    this.photos.addAll(photos);
  }

  @override
  Future<void> label(String owner, SavedDesign design) async {
    if (isFull) throw StateError('full');
    final list = designs[owner]!;
    list[list.indexWhere((other) => other.id == design.id)] = design;
  }

  final Map<String, List<String>> folders = {};

  @override
  Future<List<String>> loadFolders(String owner) async =>
      folders[owner] ?? const [];

  @override
  Future<void> saveFolders(String owner, List<String> folders) async =>
      this.folders[owner] = folders;

  final Map<String, String> ledgers = {};

  @override
  Future<String?> loadLedger(String owner) async => ledgers[owner];

  @override
  Future<void> saveLedger(String owner, String ledger) async =>
      ledgers[owner] = ledger;

  final Map<String, Uint8List> photos = {};

  @override
  Future<Map<String, Uint8List>> loadPhotos(
    String owner,
    SavedDesign design,
  ) async =>
      {
        for (final file in design.project!.imageFiles) file: photos[file]!,
      };

  @override
  Future<void> delete(String owner, String id) async =>
      designs[owner]?.removeWhere((design) => design.id == id);
}

/// Stands in for the 3D engine, which tests cannot run.
class FakeRenderer implements ProductRenderer {
  bool isBroken = false;

  /// Makes loading take until this is done.
  Future<void>? until;
  int prints = 0;
  Fabric? fabric;
  late Garment garment;
  StudioCamera camera = const StudioCamera();

  @override
  Future<void> load(Garment garment) async {
    this.garment = garment;
    await until;
    if (isBroken) throw StateError('no 3D here');
  }

  @override
  Future<void> setPrint(ui.Image print, {required bool isFinal}) async =>
      prints++;

  @override
  Future<void> setFabric(Fabric fabric, Fabric rib, Color color) async =>
      this.fabric = fabric;

  @override
  void setCamera(StudioCamera camera) => this.camera = camera;

  @override
  Future<ui.Image> capture(StudioCamera camera, Size size) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.red, BlendMode.src);
    return recorder.endRecording().toImage(4, 4);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  void dispose() {}
}

/// Keeps the pictures that would go to the gallery or the downloads.
class FakeSaver extends PictureSaver {
  final Map<String, Uint8List> pictures = {};
  bool isAllowed = true;

  @override
  Future<void> save(Uint8List png, String name) async {
    if (!isAllowed) throw const PictureNotAllowed();
    pictures[name] = png;
  }
}

/// Answers the app's requests and remembers them.
class FakeServer {
  int status = 200;
  String answer = '{}';
  bool isOffline = false;
  final List<http.Request> requests = [];

  late final client = MockClient((request) async {
    requests.add(request);
    if (isOffline) throw http.ClientException('offline');
    return http.Response(answer, status);
  });

  Map<String, dynamic> get lastBody =>
      jsonDecode(requests.last.body) as Map<String, dynamic>;
}

/// The app with a fake server and storage, opened at a chosen page.
class TestApp {
  final server = FakeServer();
  final storage = MemoryDesignStorage();
  final saver = FakeSaver();
  final session = Session();

  /// Of the studio that was opened last.
  late FakeRenderer renderer;

  /// See [FakeRenderer.until].
  Future<void>? rendererUntil;
  bool isRendererBroken = false;
  late final account = AccountService(
    ApiClient(session, client: server.client),
    session,
  );

  Future<void> open(
    WidgetTester tester,
    Widget page, {
    String? userName,
    AiService? aiService,
    ShopSearch? shopSearch,
    PrintShopDirectory? printShops,
    DeviceLocation deviceLocation = const DeviceLocation(),
    Map<String, Object> prefs = const {},
    Size size = const Size(390, 844),
    bool canSettle = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      ...prefs,
      if (userName != null) ...{'token': 'login-token', 'userName': userName},
    });
    await session.load();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CustomCraftApp(
        session: session,
        storage: storage,
        accountService: account,
        aiService: aiService,
        shopSearch: shopSearch,
        printShops: printShops,
        deviceLocation: deviceLocation,
        pictureSaver: saver,
        createRenderer: () => renderer = FakeRenderer()
          ..isBroken = isRendererBroken
          ..until = rendererUntil,
        home: page,
      ),
    );
    await (canSettle ? tester.pumpAndSettle() : tester.pump());
  }
}

Finder field(String label) => find.widgetWithText(TextFormField, label);
