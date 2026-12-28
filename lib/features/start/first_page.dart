import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:flutter/widgets.dart';

/// Where people without an account go. A preview build has no server for
/// accounts, so there everyone is a guest.
Widget firstPageForGuests() =>
    AppConfig.isPreview ? const HomeScreen() : const LoginScreen();
