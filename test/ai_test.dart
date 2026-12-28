import 'dart:convert';
import 'dart:typed_data';

import 'package:custom_craft/features/design/tools/ai_tool.dart';
import 'package:custom_craft/services/ai_service.dart';
import 'package:custom_craft/studio/ui/background_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) answer;
  late AiService ai;

  http.Response refuse(int status, String code) =>
      http.Response(jsonEncode({'code': code}), status);

  setUp(() {
    requests = [];
    answer = (_) async => http.Response.bytes(testPicture, 200);
    ai = AiService(
      baseUrl: 'https://ai.example',
      client: MockClient((request) {
        requests.add(request);
        return answer(request);
      }),
    );
  });

  Future<String> messageOf(Future<void> request) async {
    try {
      await request;
    } on AiException catch (error) {
      return error.message;
    }
    fail('This should not work');
  }

  test('sends the description, also in Arabic', () async {
    expect(await ai.draw('قطة'), testPicture);
    expect(requests.single.url, Uri.parse('https://ai.example/pictures'));
    expect(
        jsonDecode(utf8.decode(requests.single.bodyBytes)), {'prompt': 'قطة'});
  });

  test('sends the photo', () async {
    expect(await ai.cutOut(testPicture), testPicture);
    expect(requests.single.url.path, '/cutouts');
    expect(requests.single.bodyBytes, testPicture);
  });

  test('says what went wrong in plain words', () async {
    answer = (_) async => refuse(429, 'your_limit');
    expect(await messageOf(ai.draw('a cat')), contains('for today'));
    answer = (_) async => refuse(422, 'prompt_refused');
    expect(await messageOf(ai.draw('a cat')), contains('something else'));
    answer = (_) async => http.Response('<html>502</html>', 502);
    expect(await messageOf(ai.draw('a cat')), contains('try again later'));
    answer = (_) async => throw http.ClientException('offline');
    expect(await messageOf(ai.draw('a cat')), contains('connection'));
  });

  test('does not send a photo that is too large', () async {
    final photo = Uint8List(AiService.largestPhoto + 1);
    expect(await messageOf(ai.cutOut(photo)), contains('10 MB'));
    expect(requests, isEmpty);
  });

  group('the AI tool', () {
    late List<Uint8List> images;
    Future<void> open(WidgetTester tester) async {
      images = [];
      await TestApp().open(tester, AiTool(onImage: images.add), aiService: ai);
    }

    testWidgets('draws, and removes the background if wanted', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'a cat');
      await tester.tap(find.text('Without background'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate'));
      await tester.pumpAndSettle();
      expect(images, [testPicture]);
      expect([for (final r in requests) r.url.path], ['/pictures', '/cutouts']);
    });

    testWidgets('keeps the picture if its background stays', (tester) async {
      answer = (request) async => request.url.path == '/cutouts'
          ? refuse(429, 'our_limit')
          : http.Response.bytes(testPicture, 200);
      await open(tester);
      await tester.enterText(find.byType(TextField), 'a cat');
      await tester.tap(find.text('Without background'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate'));
      await tester.pumpAndSettle();
      expect(images, hasLength(1));
    });

    testWidgets('shows a refusal and keeps the text', (tester) async {
      answer = (_) async => refuse(422, 'prompt_refused');
      await open(tester);
      await tester.enterText(find.byType(TextField), 'something bad');
      await tester.tap(find.text('Generate'));
      await tester.pumpAndSettle();
      expect(find.textContaining('cannot draw this'), findsOneWidget);
      expect(find.text('something bad'), findsOneWidget);
      expect(images, isEmpty);
    });
  });

  group('removing a background', () {
    Uint8List? result;
    Future<void> open(WidgetTester tester, AiService ai) async {
      result = null;
      await TestApp().open(
        tester,
        const SizedBox(),
        aiService: ai,
      );
      final page = BackgroundSheet(
        photo: testPicture,
        onDone: (bytes) => result = bytes,
      );
      Navigator.push(
        tester.element(find.byType(SizedBox).first),
        MaterialPageRoute<void>(builder: (_) => page),
      );
      // Pictures are decoded outside of the test's clock.
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(Durations.short4));
        await tester.pump(Durations.medium2);
      }
    }

    testWidgets('sends the photo only when it is asked to', (tester) async {
      await open(tester, ai);
      expect(requests, isEmpty);
      await tester.tap(find.text('Cut out with AI'));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(Durations.short4));
        await tester.pump(Durations.medium2);
      }
      expect(requests.single.url.path, '/cutouts');
      expect(find.text('Cut out by AI'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(result, testPicture);
    });

    testWidgets('works without AI as before', (tester) async {
      await open(tester, AiService(baseUrl: ''));
      expect(find.text('Cut out with AI'), findsNothing);
      expect(find.text('Strength'), findsOneWidget);
    });
  });
}
