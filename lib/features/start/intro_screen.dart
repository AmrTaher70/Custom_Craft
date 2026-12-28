import 'dart:math' as math;

import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/features/start/first_page.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/account/sign_up_screen.dart';
import 'package:custom_craft/features/start/intro_button.dart';
import 'package:custom_craft/features/start/intro_wheel.dart';
import 'package:custom_craft/services/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

const _pages = [
  (
    background: Color(0xffCBE7E4),
    title: 'Make it\nyour own',
    text: 'Pick a hoodie, shirt, bag or phone cover, then add colors, text, '
        'shapes and photos.',
  ),
  (
    background: Color(0xffFCDDB8),
    title: 'Describe it,\nAI draws it',
    text: 'Type an idea and put the picture straight onto your product.',
  ),
  (
    background: Color(0xffF9D0CB),
    title: 'Find similar\nstyles',
    text: 'Look up your finished design on Google Lens, Shein and Bing, or '
        'message a shop that can print it.',
  ),
];

/// Introduces the app the first time it is opened.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  final _controller = PageController();
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
    value: 0,
  );
  int _page = 0;

  /// The scroll position in pages, for example 0.5 half way to the second page.
  double get _position =>
      _controller.hasClients && _controller.position.hasContentDimensions
          ? _controller.page ?? 0
          : 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      // A moment at which every scene shows its finished design.
      _loop
        ..stop()
        ..value = 0.45;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _loop.dispose();
    super.dispose();
  }

  void _showNextPage() => _controller.nextPage(
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );

  /// Sign up opens above login, so "back" always has somewhere to go.
  void _leave({required bool toSignUp}) {
    context.read<Session>().markIntroSeen();
    final navigator = Navigator.of(context);
    restartAt(context, firstPageForGuests());
    if (toSignUp && !AppConfig.isPreview) {
      openPage(navigator.context, const SignUpScreen());
    }
  }

  /// A third of the page, or more where a small screen needs it for the text.
  static double _textHeight(double pageHeight) =>
      math.max(pageHeight / 3, math.min(190, pageHeight / 2));

  Color _backgroundAt(double position) {
    final from = position.floor().clamp(0, _pages.length - 1);
    final to = (from + 1).clamp(0, _pages.length - 1);
    return Color.lerp(
      _pages[from].background,
      _pages[to].background,
      (position - from).clamp(0.0, 1.0),
    )!;
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) => Material(
          color: _backgroundAt(_position),
          child: child,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(builder: (_, box) {
                  final textHeight = _textHeight(box.maxHeight);
                  return Stack(
                    children: [
                      Positioned.fill(
                        bottom: textHeight,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (_, __) =>
                              IntroWheel(position: _position, loop: _loop),
                        ),
                      ),
                      // Covers the wheel too, so it can be swiped anywhere.
                      PageView.builder(
                        controller: _controller,
                        itemCount: _pages.length,
                        onPageChanged: (page) => setState(() => _page = page),
                        itemBuilder: (_, index) =>
                            _IntroText(index: index, height: textHeight),
                      ),
                    ],
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 24, 20),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, __) => IntroButtons(
                    position: _position,
                    pageCount: _pages.length,
                    isLastPage: _page == _pages.length - 1,
                    onNext: _showNextPage,
                    onLogIn: () => _leave(toSignUp: false),
                    onSignUp: () => _leave(toSignUp: true),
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

class _IntroText extends StatelessWidget {
  const _IntroText({required this.index, required this.height});

  final int index;
  final double height;

  @override
  Widget build(BuildContext context) {
    final page = _pages[index];
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        height: height,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                page.title,
                style: const TextStyle(
                  fontFamily: displayFont,
                  fontSize: 42,
                  height: 1.02,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                page.text,
                style: const TextStyle(
                  fontFamily: displayFont,
                  fontSize: 18,
                  height: 1.35,
                  color: Color(0xff3A5B62),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
