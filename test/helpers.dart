import 'dart:convert';

import 'package:custom_craft/main.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/services/image_generator.dart';
import 'package:custom_craft/services/session.dart';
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
  Future<void> save(String owner, SavedDesign design) async {
    if (isFull) throw StateError('full');
    designs.putIfAbsent(owner, () => []).add(design);
  }

  @override
  Future<void> delete(String owner, String id) async =>
      designs[owner]?.removeWhere((design) => design.id == id);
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
  final session = Session();
  late final account = AccountService(
    ApiClient(session, client: server.client),
    session,
  );

  Future<void> open(
    WidgetTester tester,
    Widget page, {
    String? userName,
    ImageGenerator? imageGenerator,
    Size size = const Size(390, 844),
  }) async {
    SharedPreferences.setMockInitialValues({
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
        imageGenerator: imageGenerator,
        home: page,
      ),
    );
    await tester.pumpAndSettle();
  }
}

Finder field(String label) => find.widgetWithText(TextFormField, label);
