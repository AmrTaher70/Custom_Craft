import 'package:custom_craft/features/account/change_password_screen.dart';
import 'package:custom_craft/features/account/contact_screen.dart';
import 'package:custom_craft/features/account/forgot_password_screen.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/account/profile_screen.dart';
import 'package:custom_craft/features/account/reset_password_screen.dart';
import 'package:custom_craft/features/account/sign_up_screen.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  late TestApp app;
  setUp(() => app = TestApp());

  Future<void> tap(WidgetTester tester, String label) async {
    final button = find.widgetWithText(ElevatedButton, label);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  group('login', () {
    Future<void> logIn(WidgetTester tester) async {
      await tester.enterText(field('Email'), 'sara@example.com');
      await tester.enterText(field('Password'), 'Secret!1');
      await tap(tester, 'Log in');
    }

    testWidgets('opens Home and remembers the user', (tester) async {
      app.server.answer = '{"token": "abc", "userName": "Sara"}';
      await app.open(tester, const LoginScreen());
      await logIn(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(app.session.userName, 'Sara');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), 'abc');
    });

    testWidgets('does not store the login when not remembered', (tester) async {
      app.server.answer = '{"token": "abc", "userName": "Sara"}';
      await app.open(tester, const LoginScreen());
      await tester.tap(find.byType(Checkbox));
      await logIn(tester);

      expect(app.session.isLoggedIn, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), isNull);
    });

    testWidgets('explains a wrong password', (tester) async {
      app.server.status = 401;
      await app.open(tester, const LoginScreen());
      await logIn(tester);

      expect(find.textContaining('Wrong email address'), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    });

    testWidgets('explains a lost connection', (tester) async {
      app.server.isOffline = true;
      await app.open(tester, const LoginScreen());
      await logIn(tester);

      expect(find.textContaining('Could not reach the server'), findsOneWidget);
    });

    testWidgets('can be skipped', (tester) async {
      await app.open(tester, const LoginScreen());
      await tester.ensureVisible(find.text('Continue without an account'));
      await tester.tap(find.text('Continue without an account'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(app.session.isGuest, isTrue);
    });
  });

  testWidgets('sign up shows why the server refused', (tester) async {
    app.server
      ..status = 400
      ..answer = 'This email is already in use!';
    await app.open(tester, const SignUpScreen());
    await tester.enterText(field('User name'), 'Sara');
    await tester.enterText(field('Email'), 'sara@example.com');
    await tester.enterText(field('Password'), 'Secret!1');
    await tester.enterText(field('Confirm password'), 'Secret!1');
    await tap(tester, 'Sign up');

    expect(find.textContaining('already in use'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  group('change password', () {
    Future<void> change(
      WidgetTester tester, {
      String confirm = 'Newer!22',
    }) async {
      await app.open(tester, const ProfileScreen(), userName: 'Sara');
      app.server.requests.clear();
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      await tester.enterText(field('Current password'), 'Secret!1');
      await tester.enterText(field('New password'), 'Newer!22');
      await tester.enterText(field('Confirm password'), confirm);
      await tap(tester, 'Save');
    }

    testWidgets('reports success only when the server accepts', (tester) async {
      app.server.answer = 'Password Changed';
      await change(tester);

      expect(find.text('Your password was changed.'), findsOneWidget);
      expect(find.byType(ChangePasswordScreen), findsNothing);
      expect(
        app.server.requests.single.headers['Authorization'],
        'Bearer login-token',
      );
    });

    testWidgets('reports a refusal', (tester) async {
      app.server.status = 400;
      await change(tester);

      expect(find.textContaining('was not changed'), findsOneWidget);
      expect(find.byType(ChangePasswordScreen), findsOneWidget);
    });

    testWidgets('reports a refusal sent as success: false', (tester) async {
      app.server.answer = '{"success": false}';
      await change(tester);

      expect(find.textContaining('was not changed'), findsOneWidget);
    });

    testWidgets('does not send passwords that differ', (tester) async {
      await change(tester, confirm: 'Different!3');

      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(app.server.requests, isEmpty);
    });

    testWidgets('can be opened again, with empty fields', (tester) async {
      app.server.answer = 'Password Changed';
      await change(tester);
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();

      expect(find.byType(ChangePasswordScreen), findsOneWidget);
      expect(find.text('Newer!22'), findsNothing);
    });
  });

  group('forgotten password', () {
    Future<void> request(WidgetTester tester) async {
      await app.open(tester, const ForgotPasswordScreen());
      await tester.enterText(field('Email'), 'sara@example.com');
      await tap(tester, 'Send');
    }

    testWidgets('an unknown address gets no "email sent"', (tester) async {
      app.server.status = 404;
      await request(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('could not send'), findsOneWidget);
    });

    testWidgets('resets with the token from the server', (tester) async {
      app.server.answer = '{"token": "reset-token"}';
      await request(tester);
      expect(app.session.isLoggedIn, isFalse);

      await tap(tester, 'Reset password');
      expect(field('Code from the email'), findsNothing);
      await tester.enterText(field('New password'), 'Newer!22');
      await tester.enterText(field('Confirm password'), 'Newer!22');
      await tap(tester, 'Save');

      expect(app.server.lastBody['token'], 'reset-token');
      expect(app.server.lastBody['email'], 'sara@example.com');
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.textContaining('password was changed'), findsOneWidget);
    });

    testWidgets('asks for the emailed code when the server keeps the token',
        (tester) async {
      app.server.answer = 'Email sent';
      await request(tester);
      await tap(tester, 'Reset password');
      await tester.enterText(field('Code from the email'), '1234');
      await tester.enterText(field('New password'), 'Newer!22');
      await tester.enterText(field('Confirm password'), 'Newer!22');
      await tap(tester, 'Save');

      expect(app.server.lastBody['token'], '1234');
    });

    testWidgets('reports a refused reset', (tester) async {
      app.server.status = 400;
      await app.open(
        tester,
        const ResetPasswordScreen(email: 'sara@example.com', token: 'old'),
      );
      await tester.enterText(field('New password'), 'Newer!22');
      await tester.enterText(field('Confirm password'), 'Newer!22');
      await tap(tester, 'Save');

      expect(find.textContaining('was not changed'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });
  });

  testWidgets('sign out works when the server refuses', (tester) async {
    app.server.status = 401;
    await app.open(tester, const ProfileScreen(), userName: 'Sara');
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(app.session.isLoggedIn, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('token'), isNull);
  });

  testWidgets('guests see a way to log in', (tester) async {
    await app.open(tester, const ProfileScreen());
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Sign out'), findsNothing);
    await tester.tap(find.text('Log in or sign up'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  test('support emails carry the current message and the name', () {
    final email = supportEmail(
      userName: 'Sara',
      subject: 'Two words',
      message: 'A & B',
    );
    expect(email.toString(), contains('subject=Two%20words'));
    expect(email.queryParameters['body'], 'A & B\n\nFrom: Sara');
  });

  group('designs from before logging in', () {
    Future<void> openAsSara(WidgetTester tester) async {
      app.storage.designs['guest'] = [
        SavedDesign(id: '1', image: testPicture, givenName: 'Beach'),
        SavedDesign(id: '2', image: testPicture, givenName: 'Forest'),
      ];
      await app.open(tester, const HomeScreen(), userName: 'Sara');
      expect(find.text('Beach'), findsNothing);
    }

    testWidgets('can be added', (tester) async {
      await openAsSara(tester);
      await tap(tester, 'Add them');
      expect(find.text('Beach'), findsOneWidget);
      expect(find.text('Forest'), findsOneWidget);
      expect(find.textContaining('before logging in'), findsNothing);
      // Without a server that has them, the originals stay.
      expect(app.storage.designs['guest'], hasLength(2));
    });

    testWidgets('can stay where they are', (tester) async {
      await openAsSara(tester);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.textContaining('before logging in'), findsNothing);
      expect(app.storage.designs['user:Sara'], isNull);
    });
  });

  testWidgets('the profile says where designs are', (tester) async {
    await app.open(tester, const ProfileScreen());
    expect(find.text('Your designs are kept on this device.'), findsOneWidget);
  });
}
