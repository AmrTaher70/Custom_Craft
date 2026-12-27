import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/start/intro_screen.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Shows the logo while the session loads, then opens the right first page.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..forward();
  late final _slide =
      Tween(begin: const Offset(0, 15), end: Offset.zero).animate(_animation);

  @override
  void initState() {
    super.initState();
    _openFirstPage();
  }

  Future<void> _openFirstPage() async {
    final session = context.read<Session>();
    await Future.wait([
      session.load(),
      Future<void>.delayed(const Duration(seconds: 2)),
    ]);
    if (!mounted) return;
    restartAt(
      context,
      session.isLoggedIn
          ? const HomeScreen()
          : session.introSeen
              ? const LoginScreen()
              : const IntroScreen(),
    );
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(AssetsData.logo, height: 107, width: 128),
              const SizedBox(height: 8),
              SlideTransition(
                position: _slide,
                child: Text(
                  'Custom Craft',
                  style: GoogleFonts.lora(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    fontStyle: FontStyle.italic,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
