import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/account/sign_up_screen.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/start/intro_screen.dart';
import 'package:custom_craft/features/start/splash_screen.dart';
import 'package:custom_craft/main.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const _singleImages = [
  AssetsData.logo,
  AssetsData.googleLensLogo,
  AssetsData.sheIn,
  AssetsData.bingLogo,
  AssetsData.printLegLogo,
  AssetsData.printTshirtLogo,
  AssetsData.kafLogo,
  AssetsData.forgetPassword,
  AssetsData.newPassword,
  AssetsData.createNewPassword,
  AssetsData.goConfirmEmail,
  AssetsData.homePage,
  AssetsData.imageProfile,
  AssetsData.rocket,
  ...AssetsData.introProducts,
];

/// The introduction moves forever, so waiting for it to settle needs the
/// device's "reduce motion" setting.
void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  testWidgets('the introduction leads to login', (tester) async {
    _reduceMotion(tester);
    final app = TestApp();
    await app.open(tester, const IntroScreen());
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    expect(
        find.text('Describe it,\nAI draws it').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(app.session.introSeen, isTrue);
  });

  testWidgets('sign up from the introduction can go back to login',
      (tester) async {
    _reduceMotion(tester);
    await TestApp().open(tester, const IntroScreen());
    for (var page = 0; page < 2; page++) {
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.byTooltip('Next'), findsNothing);
    await tester.tap(find.text('Sign up'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);

    final logIn = find.widgetWithText(TextButton, 'Log in');
    await tester.ensureVisible(logIn);
    await tester.tap(logIn);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('the introduction fits small screens with large text',
      (tester) async {
    _reduceMotion(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await TestApp().open(
      tester,
      const IntroScreen(),
      size: const Size(320, 480),
    );
    for (var page = 0; page < 2; page++) {
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  for (final (name, preferences, page) in [
    ('new users the introduction', <String, Object>{}, IntroScreen),
    ('returning users login', <String, Object>{'introSeen': true}, LoginScreen),
    (
      'returning guests Home',
      <String, Object>{'introSeen': true, 'isGuest': true},
      HomeScreen,
    ),
    (
      'logged-in users Home',
      <String, Object>{'token': 'login-token', 'userName': 'Sara'},
      HomeScreen,
    ),
  ]) {
    testWidgets('the opening animation shows $name', (tester) async {
      final app = TestApp();
      await app.open(tester, const SizedBox());
      SharedPreferences.setMockInitialValues(preferences);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        CustomCraftApp(session: app.session, storage: app.storage),
      );
      // The pictures are decoded outside the test's own clock.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1400));
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(page), findsNothing);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.byType(page), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('all bundled images exist', (tester) async {
    // Case matters on web servers and Android, unlike on Windows and macOS.
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(
      manifest.listAssets(),
      containsAll({
        ..._singleImages,
        ...AssetsData.shapes,
        ...AssetsData.icons,
        for (final product in Catalog.current.products) ...[
          product.picture,
          for (final (picture, _)
              in product.photos?.sides ?? const <(String, int)>[])
            picture,
        ],
      }),
    );
  });
}
