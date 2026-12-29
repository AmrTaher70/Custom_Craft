import 'dart:convert';

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/services/feedback_service.dart';
import 'package:custom_craft/widgets/feedback_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

void main() {
  late List<http.Request> requests;
  late int status;
  setUp(() {
    requests = [];
    status = 200;
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844)}) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      Provider(
        create: (_) => FeedbackService(
          baseUrl: 'https://ai.example.com',
          client: MockClient((request) async {
            requests.add(request);
            return http.Response('{}', status);
          }),
        ),
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const FeedbackSheet(about: 'Custom Craft 1'),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('feedback goes to the server', (tester) async {
    await open(tester);
    await openSheet(tester);
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(requests, isEmpty, reason: 'nothing was written');

    await tester.tap(find.text('3D view'));
    await tester.enterText(find.byType(TextField), ' The hood is cut off ');
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(requests.single.url.path, '/feedback');
    expect(jsonDecode(requests.single.body), {
      'kind': '3d',
      'message': 'The hood is cut off',
      'about': 'Custom Craft 1',
    });
    expect(find.byType(FeedbackSheet), findsNothing);
    expect(find.text('Thank you. Your feedback was sent.'), findsOneWidget);

    await openSheet(tester);
    expect(find.textContaining('The hood'), findsNothing);
  });

  testWidgets('what was written survives an error and closing', (tester) async {
    status = 429;
    await open(tester);
    await openSheet(tester);
    await tester.enterText(find.byType(TextField), 'Too slow');
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Send as an email'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(FeedbackSheet), findsNothing);
    await openSheet(tester);
    expect(find.text('Too slow'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
  });

  testWidgets('the form fits large text above a keyboard', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 640));
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    status = 500;
    await openSheet(tester);
    await tester.enterText(find.byType(TextField), 'A');
    await tester.pump();
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Send as an email'));
    await tester.enterText(find.byType(TextField), '');
  });

  test('an email carries the same words', () {
    final email = FeedbackService.email(FeedbackKind.idea, 'More & more', 'v1');
    expect(email.scheme, 'mailto');
    expect(email.queryParameters['body'], contains('More & more'));
  });
}
