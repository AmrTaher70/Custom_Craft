import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/account/sign_up_screen.dart';
import 'package:custom_craft/features/start/intro_screen.dart';
import 'package:custom_craft/models/product.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _singleImages = [
  AssetsData.logo,
  AssetsData.background,
  AssetsData.onBoarding1,
  AssetsData.onBoarding2,
  AssetsData.onBoarding3,
  AssetsData.googleLensLogo,
  AssetsData.sheIn,
  AssetsData.bingLogo,
  AssetsData.printLegLogo,
  AssetsData.printTshirtLogo,
  AssetsData.kafLogo,
  AssetsData.forgetPassword,
  AssetsData.newPassword,
  AssetsData.createNewPassword,
  AssetsData.onBoardingBackground,
  AssetsData.goConfirmEmail,
  AssetsData.contactUsBackground,
  AssetsData.homePage,
  AssetsData.imageProfile,
  AssetsData.navBarBackground,
];

void main() {
  testWidgets('the introduction leads to login', (tester) async {
    final app = TestApp();
    await app.open(tester, const IntroScreen());
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    expect(find.text('AI Image Generator'), findsOneWidget);

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(app.session.introSeen, isTrue);
  });

  testWidgets('sign up from the introduction can go back to login',
      (tester) async {
    await TestApp().open(tester, const IntroScreen());
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);

    final logIn = find.widgetWithText(TextButton, 'Log in');
    await tester.ensureVisible(logIn);
    await tester.tap(logIn);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('all bundled images exist', (tester) async {
    // Case matters on web servers and Android, unlike on Windows and macOS.
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(
      manifest.listAssets(),
      containsAll({
        ..._singleImages,
        ...AssetsData.shapes,
        ...AssetsData.icons,
        for (final product in Product.all) ...product.sides,
      }),
    );
  });
}
