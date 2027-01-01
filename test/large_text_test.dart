import 'package:custom_craft/features/account/change_password_screen.dart';
import 'package:custom_craft/features/account/contact_screen.dart';
import 'package:custom_craft/features/account/forgot_password_screen.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/account/profile_screen.dart';
import 'package:custom_craft/features/account/sign_up_screen.dart';
import 'package:custom_craft/features/design/design_screen.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/home/my_designs_screen.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/similar_products_screen.dart';
import 'package:custom_craft/features/start/intro_screen.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:custom_craft/features/printing/print_shop_screen.dart';
import 'package:custom_craft/features/printing/print_shops_screen.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/print_shop_directory.dart';

import 'helpers.dart';

/// Every page on a small phone, with text as large as phones can make it.
void main() {
  final pages = <Widget>[
    const IntroScreen(),
    const HomeScreen(),
    const MyDesignsScreen(),
    const ProductScreen(),
    const ProfileScreen(),
    const ContactScreen(),
    const LoginScreen(),
    const SignUpScreen(),
    const ForgotPasswordScreen(),
    const ChangePasswordScreen(),
    const DesignScreen(),
    SavedDesignScreen(
      design: DesignSubject(image: testPicture),
      onEdit: () {},
      onExport: () {},
    ),
    SimilarProductsScreen(design: DesignSubject(image: testPicture)),
    PrintShopsScreen(design: DesignSubject(image: testPicture)),
    PrintShopScreen(
      from: 'the middle of Cairo',
      design: DesignSubject(image: testPicture),
      near: const NearbyShop(
        PrintShop(
          id: '1',
          name: 'A print shop with quite a long name',
          latitude: 30,
          longitude: 31,
          address: '12 A street with a long name, Cairo',
          phones: ['+20 2 1234 5678'],
        ),
        1.2,
      ),
    ),
  ];
  for (final page in pages) {
    for (final scale in const [1.3, 2.0]) {
      testWidgets('${page.runtimeType} fits text at $scale', (tester) async {
        final app = TestApp();
        app.storage.designs['guest'] = [
          SavedDesign(
            id: '1',
            image: testPicture,
            givenName: 'A design with quite a long name',
            folder: 'Summer holidays',
            project: DesignDocument(
              id: '1',
              name: 'T-Shirt',
              createdAt: DateTime(2025),
              updatedAt: DateTime(2025),
              productId: 'tshirt',
              modelVersion: 1,
              color: Colors.black,
              fabric: 'cotton',
            ),
          ),
        ];
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        // The introduction would never settle.
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        await app.open(tester, page, size: const Size(320, 640));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
