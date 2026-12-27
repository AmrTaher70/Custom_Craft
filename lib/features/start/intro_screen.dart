import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/account/sign_up_screen.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

const _pages = [
  (
    image: AssetsData.onBoarding1,
    title: 'Design Tools',
    text: 'Personalize your wardrobe effortlessly with our design tools in '
        'Custom Craft, tailoring your style to reflect your unique taste.',
  ),
  (
    image: AssetsData.onBoarding2,
    title: 'AI Image Generator',
    text: 'Transform ideas into captivating visuals with our AI image '
        'generator for a personalized and immersive creative experience.',
  ),
  (
    image: AssetsData.onBoarding3,
    title: 'Searching For Similar',
    text: 'Discover personalized styles with our Search for Similar feature '
        'in Custom Craft, enhancing your outfit customization experience.',
  ),
];

/// Introduces the app the first time it is opened.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showPage(int page) => _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );

  /// Sign up opens above login, so "back" always has somewhere to go.
  void _leave({required bool toSignUp}) {
    context.read<Session>().markIntroSeen();
    final navigator = Navigator.of(context);
    restartAt(context, const LoginScreen());
    if (toSignUp) openPage(navigator.context, const SignUpScreen());
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _page == _pages.length - 1;
    return AppBackground(
      child: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Image.asset(AssetsData.onBoardingBackground),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (page) => setState(() => _page = page),
                      itemBuilder: (_, index) => _IntroPage(index: index),
                    ),
                  ),
                  SmoothPageIndicator(
                    controller: _controller,
                    count: _pages.length,
                    effect: const ExpandingDotsEffect(
                      activeDotColor: AppColors.primary,
                      dotHeight: 4,
                      dotWidth: 6,
                      spacing: 5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Visibility.maintain(
                    visible: !isLastPage,
                    child: IconButton.filled(
                      tooltip: 'Next',
                      iconSize: 28,
                      onPressed: () => _showPage(_page + 1),
                      icon: const Icon(Icons.arrow_right_alt_outlined),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primary,
                            ),
                            onPressed: () => _leave(toSignUp: true),
                            child: const Text('Sign Up'),
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => _leave(toSignUp: false),
                            child: const Text('Log in'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final page = _pages[index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        children: [
          Expanded(child: Image.asset(page.image)),
          const SizedBox(height: 24),
          Text(page.title, style: AppTextStyles.pageTitle),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              page.text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: AppColors.mutedText),
            ),
          ),
        ],
      ),
    );
  }
}
