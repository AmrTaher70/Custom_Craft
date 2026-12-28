import 'dart:convert';
import 'dart:typed_data';

import 'package:custom_craft/models/design_sync.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/services/cloud_designs.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/material.dart' hide Matrix4;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

import '../tool/stand_in/cloud_server.dart';
import 'helpers.dart';

/// One phone or browser, with its own storage.
class _Device {
  _Device(this.server);

  final CloudServer server;
  final storage = MemoryDesignStorage();
  final session = Session();
  final List<String> requests = [];
  bool isOffline = false;
  String? editing;
  final List<String> replaced = [];

  /// Runs before a request is answered.
  Future<void> Function(http.Request request)? before;

  late final designs = SavedDesignsModel(storage);
  late final sync = DesignSync(
    designs: designs,
    storage: storage,
    cloud: CloudDesigns(ApiClient(session, client: MockClient(_answer))),
    isBeingEdited: (id) => id == editing,
    onReplace: replaced.add,
  );

  Future<http.Response> _answer(http.Request request) async {
    requests.add('${request.method} ${request.url.path}');
    await before?.call(request);
    if (isOffline) throw http.ClientException('offline');
    final answer = server.handle(
      request.method,
      request.url,
      request.headers['Authorization'],
      request.bodyBytes,
    );
    return http.Response.bytes(answer.body, answer.status);
  }

  Future<void> logIn(String token, [String userName = 'Sara']) async {
    await session.start(token: token, userName: userName, remember: false);
    await designs.showDesignsOf(userName);
    await sync.run();
  }

  List<String> get names =>
      [for (final design in designs.designs) design.name]..sort();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CloudServer server;
  late String token;
  late _Device phone;
  late _Device laptop;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = CloudServer();
    token = server.register('sara@example.com', 'Sara', 'Secret!1');
    phone = _Device(server);
    laptop = _Device(server);
    addTearDown(() {
      phone.sync.dispose();
      laptop.sync.dispose();
    });
  });

  final photo = Uint8List.fromList(utf8.encode('a photo'));

  DesignDocument project(String id, {int minute = 0, bool withPhoto = false}) =>
      DesignDocument(
        id: id,
        name: 'T-Shirt',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026, 1, 1, 0, minute),
        productId: 'tshirt',
        modelVersion: 1,
        color: Colors.black,
        fabric: 'cotton',
        elements: [
          if (withPhoto)
            DesignElement(
              id: 'e',
              name: 'Photo',
              content: ImageContent(fileNameOf(photo)),
              anchor: Anchor(
                part: 'front',
                position: Vector3(0, 1, 0),
                normal: Vector3(0, 0, 1),
              ),
              width: 0.2,
            ),
        ],
      );

  Future<SavedDesign> make(
    _Device device,
    String id, {
    String? name,
    int minute = 0,
    bool withPhoto = false,
  }) async {
    await device.designs.add(
      testPicture,
      project: project(id, minute: minute, withPhoto: withPhoto),
      photos: {if (withPhoto) fileNameOf(photo): photo},
    );
    if (name != null) {
      await device.designs.rename(device.designs.design(id)!, name);
    }
    return device.designs.design(id)!;
  }

  test('a design appears on the other device, with photos and folder',
      () async {
    await phone.logIn(token);
    final design = await make(phone, '1', name: 'Beach', withPhoto: true);
    await phone.designs.addFolder('Summer');
    await phone.designs.move(design, 'Summer');
    await phone.sync.run();
    await laptop.logIn(token);

    final copy = laptop.designs.designs.single;
    expect(copy.name, 'Beach');
    expect(copy.image, testPicture);
    expect(laptop.designs.folders, ['Summer']);
    expect(copy.project!.toJson(), design.project!.toJson());
    expect((await laptop.designs.photosOf(copy)).values.single, photo);
    expect(laptop.storage.designs['user:Sara'], hasLength(1));
    expect(laptop.sync.state, SyncState.done);
  });

  test('nothing is sent when nothing changed', () async {
    await phone.logIn(token);
    await make(phone, '1');
    await phone.sync.run();
    phone.requests.clear();
    await phone.sync.run();
    expect(phone.requests, ['GET /api/Designs']);
  });

  test('changes and deletions travel both ways', () async {
    await phone.logIn(token);
    await make(phone, '1', name: 'One');
    await make(phone, '2', name: 'Two');
    await phone.sync.run();
    await laptop.logIn(token);

    await make(laptop, '1', name: 'One, better', minute: 5);
    await laptop.designs.remove(laptop.designs.design('2')!);
    await laptop.sync.run();
    await phone.sync.run();
    expect(phone.names, ['One, better']);
    expect(phone.storage.designs['user:Sara'], hasLength(1));
    expect(phone.replaced, unorderedEquals(['1', '2']));
  });

  test('a design changed on both devices is kept twice', () async {
    await phone.logIn(token);
    await make(phone, '1', name: 'Shirt');
    await phone.sync.run();
    await laptop.logIn(token);

    await make(laptop, '1', name: 'Laptop', minute: 5);
    await laptop.sync.run();
    await make(phone, '1', name: 'Phone', minute: 6);
    await phone.sync.run();
    await phone.sync.run();
    await laptop.sync.run();
    expect(phone.names, ['Laptop', 'Phone copy']);
    expect(laptop.names, phone.names);
  });

  test('a change wins over a deletion elsewhere', () async {
    await phone.logIn(token);
    await make(phone, '1');
    await make(phone, '2');
    await phone.sync.run();
    await laptop.logIn(token);

    // Deleted here, changed there.
    await laptop.designs.remove(laptop.designs.design('1')!);
    await make(phone, '1', name: 'Kept', minute: 9);
    // Changed here, deleted there.
    await make(laptop, '2', name: 'Kept too', minute: 9);
    await phone.designs.remove(phone.designs.design('2')!);
    await phone.sync.run();
    await laptop.sync.run();
    await phone.sync.run();
    expect(laptop.names, ['Kept', 'Kept too']);
    expect(phone.names, laptop.names);
  });

  test('work without a connection is sent later', () async {
    await phone.logIn(token);
    phone.isOffline = true;
    final design = await make(phone, '1');
    await phone.sync.run();
    expect(phone.sync.state, SyncState.offline);
    expect(phone.designs.designs, [design]);

    phone.isOffline = false;
    await phone.sync.run();
    expect(phone.sync.state, SyncState.done);
    expect(server.revisionsOf('Sara'), {'1': 1});
  });

  test('stopping anywhere on the way loses nothing', () async {
    for (var stopAt = 1; stopAt <= 7; stopAt++) {
      server = CloudServer();
      token = server.register('sara@example.com', 'Sara', 'Secret!1');
      final from = _Device(server);
      final to = _Device(server);
      await from.logIn(token);
      await make(from, '1', name: 'Beach', withPhoto: true);
      for (final device in [from, to]) {
        var count = 0;
        device.before = (_) async => device.isOffline = ++count == stopAt;
        await (device == to ? device.logIn(token) : device.sync.run());
        device
          ..before = null
          ..isOffline = false;
        await device.sync.run();
        expect(device.sync.state, SyncState.done, reason: 'at $stopAt');
      }
      expect(to.names, ['Beach'], reason: 'at $stopAt');
      final design = to.designs.designs.single;
      expect(await to.designs.photosOf(design), hasLength(1));
      from.sync.dispose();
      to.sync.dispose();
    }
  });

  test('a lost answer does not make a second copy', () async {
    await phone.logIn(token);
    await make(phone, '1', name: 'Beach');
    // The server stores it, but the phone does not hear of it.
    phone.before = (request) async {
      if (request.method != 'PUT' || !request.url.path.contains('Designs/')) {
        return;
      }
      server.handle(
        request.method,
        request.url,
        request.headers['Authorization'],
        request.bodyBytes,
      );
      phone.isOffline = true;
    };
    await phone.sync.run();
    expect(phone.sync.state, SyncState.offline);
    phone
      ..before = null
      ..isOffline = false;
    await phone.sync.run();
    expect(phone.names, ['Beach']);
    expect(server.revisionsOf('Sara'), {'1': 1});
  });

  test('a design that is open in the studio is not replaced', () async {
    await phone.logIn(token);
    await make(phone, '1', name: 'Shirt');
    await phone.sync.run();
    await laptop.logIn(token);
    await make(laptop, '1', name: 'Better', minute: 5);
    await laptop.sync.run();

    phone.editing = '1';
    await phone.sync.run();
    expect(phone.names, ['Shirt']);
    phone.editing = null;
    await phone.sync.run();
    expect(phone.names, ['Better']);
  });

  test('a change made during a download stays', () async {
    await phone.logIn(token);
    await make(phone, '1', name: 'Shirt');
    await phone.sync.run();
    await laptop.logIn(token);
    await make(laptop, '1', name: 'Laptop', minute: 5);
    await laptop.sync.run();

    phone.before = (request) async {
      if (!request.url.path.endsWith('Designs/1')) return;
      phone.before = null;
      await make(phone, '1', name: 'Phone', minute: 7);
    };
    await phone.sync.run();
    await phone.sync.run();
    expect(phone.names, ['Laptop', 'Phone copy']);
  });

  test('nothing goes to the account of the next user', () async {
    final other = server.register('omar@example.com', 'Omar', 'Secret!1');
    await phone.logIn(token);
    await make(phone, '1');
    await make(phone, '2');
    phone.before = (request) async {
      if (!request.url.path.endsWith('missing')) return;
      phone.before = null;
      await phone.session
          .start(token: other, userName: 'Omar', remember: false);
      await phone.designs.showDesignsOf('Omar');
    };
    await phone.sync.run();
    await phone.sync.run();
    expect(server.revisionsOf('Omar'), isEmpty);
    expect(phone.designs.designs, isEmpty);
    expect(phone.storage.designs['user:Sara'], hasLength(2));
  });

  test('an expired login is noticed, and a new one continues', () async {
    await phone.logIn(token);
    server.forgetLogins();
    await make(phone, '1');
    await phone.sync.run();
    expect(phone.sync.state, SyncState.loggedOut);

    final answer = server.handle(
      'POST',
      Uri.parse('/api/Account/login'),
      null,
      utf8.encode(
        jsonEncode({'email': 'sara@example.com', 'password': 'Secret!1'}),
      ),
    );
    final newToken = (jsonDecode(utf8.decode(answer.body)) as Map)['token'];
    await phone.session.start(
      token: newToken as String,
      userName: 'Sara',
      remember: false,
    );
    phone.sync.onLogin();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(phone.sync.state, SyncState.done);
    expect(server.revisionsOf('Sara'), {'1': 1});
  });

  test('a design of a newer app is left alone', () async {
    await phone.logIn(token);
    await make(phone, '1', name: 'Shirt');
    await phone.sync.run();
    final newer = jsonDecode(
      server.contentOf('Sara', '1')['project'] as String,
    ) as Map<String, dynamic>
      ..['schema'] = 99;
    server.handle(
      'PUT',
      Uri.parse('/api/Designs/1'),
      'Bearer $token',
      utf8.encode(
        jsonEncode({'baseRevision': 1, 'project': jsonEncode(newer)}),
      ),
    );
    await phone.sync.run();
    await phone.sync.run();
    expect(phone.names, ['Shirt']);
    expect(phone.sync.skipped, 1);
    expect(server.revisionsOf('Sara'), {'1': 2});
  });

  group('guest designs', () {
    setUp(() async {
      await phone.designs.showDesignsOf(null);
      await make(phone, '1', name: 'Mine', withPhoto: true);
      await make(phone, '2', name: 'Mine too');
    });

    test('move into the account and only then leave the guest', () async {
      await phone.logIn(token);
      expect(phone.names, isEmpty);
      expect(phone.designs.guestDesigns, hasLength(2));

      phone.isOffline = true;
      expect(await phone.designs.takeGuestDesigns(), isTrue);
      await phone.sync.run();
      expect(phone.names, ['Mine', 'Mine too']);
      expect(phone.designs.guestDesigns, isEmpty);
      expect(phone.storage.designs['guest'], hasLength(2));

      phone.isOffline = false;
      await phone.sync.run();
      expect(server.revisionsOf('Sara'), hasLength(2));
      expect(phone.storage.designs['guest'], isEmpty);

      await laptop.logIn(token);
      expect(laptop.names, ['Mine', 'Mine too']);
    });

    test('stay when the user does not want them in the account', () async {
      await phone.logIn(token);
      await phone.sync.run();
      expect(server.revisionsOf('Sara'), isEmpty);
      await phone.designs.showDesignsOf(null);
      expect(phone.names, ['Mine', 'Mine too']);
    });

    test('stay when there is no room for the copies', () async {
      await phone.logIn(token);
      phone.storage.isFull = true;
      expect(await phone.designs.takeGuestDesigns(), isFalse);
      expect(phone.designs.guestDesigns, hasLength(2));
      expect(phone.storage.designs['guest'], hasLength(2));
    });
  });

  test('designs only travel over a safe connection', () {
    expect(CloudDesigns.isAvailableAt('https://example.com/api'), isTrue);
    expect(CloudDesigns.isAvailableAt('http://127.0.0.1:8140/api'), isTrue);
    expect(CloudDesigns.isAvailableAt('http://example.com/api'), isFalse);
    expect(CloudDesigns.isAvailableAt(''), isFalse);
  });
}
