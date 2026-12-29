import 'dart:async';
import 'dart:math' as math;

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/features/start/first_page.dart';
import 'package:custom_craft/features/start/intro_screen.dart';
import 'package:custom_craft/features/start/logo_painter.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/catalog/catalog_files.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/studio/render/lazy_renderer.dart';
import 'package:custom_craft/widgets/stitched_ring.dart';
import 'package:custom_craft/widgets/tinted_picture.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Where the logo sits. The next page grows out of the same point.
const _logoAlignment = Alignment(0, -0.08);

const _productColors = [
  AppColors.orange,
  AppColors.mint,
  AppColors.red,
  AppColors.yellow,
  AppColors.sky,
  Colors.white,
];

/// Plays the opening animation while the session loads, then opens the right
/// first page.
///
/// A thread sews a circle, the products ride around on it, and everything winds
/// up into the logo.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  /// For people who have seen it before.
  static const _shortDuration = Duration(milliseconds: 1500);
  bool _started = false;

  @override
  void initState() {
    super.initState();
    // Browsers show the logo of web/index.html until the pictures are here.
    if (kIsWeb) WidgetsBinding.instance.deferFirstFrame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _openFirstPage();
  }

  Future<void> _openFirstPage() async {
    final session = context.read<Session>();
    await (session.load(), Catalog.shared()).wait;
    if (!mounted) return;
    // Browsers also open the app when a page is loaded again. The animation is
    // for the first visit, after the long download.
    final isOpening = !kIsWeb || !session.introSeen;
    if (isOpening) {
      if (session.introSeen) _animation.duration = _shortDuration;
      await _play();
      if (!mounted) return;
    }
    if (kIsWeb) {
      // Home shows these. They arrive while people read the introduction.
      for (final product in Catalog.current.offered) {
        unawaited(
          precacheImage(
            CatalogFiles.shared.picture(product.picture),
            context,
          ),
        );
      }
      // On the web nothing of the 3D view is here yet. It comes while people
      // look around, but not during the move to the next page.
      Timer(const Duration(milliseconds: 800), LazyRenderer.prefetch);
      if (!isOpening) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _show());
      }
    }
    restartAt(
      context,
      session.isLoggedIn || session.isGuest
          ? const HomeScreen()
          : session.introSeen
              ? firstPageForGuests()
              : const IntroScreen(),
      isInstant: !isOpening,
      revealFrom:
          MediaQuery.of(context).disableAnimations ? null : _logoAlignment,
    );
  }

  /// Lets browsers take away the logo of web/index.html.
  void _show() {
    if (kIsWeb) WidgetsBinding.instance.allowFirstFrame();
  }

  Future<void> _play() async {
    if (MediaQuery.of(context).disableAnimations) {
      _show();
      _animation.value = 1;
      return Future<void>.delayed(const Duration(seconds: 1));
    }
    // Decoding pictures during the animation would make it stutter.
    await Future.wait([
      for (final picture in [...AssetsData.introProducts, AssetsData.rocket])
        precacheImage(AssetImage(picture), context),
    ]);
    if (!mounted) return;
    _show();
    await _animation.forward().orCancel.catchError((_) {});
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: AppColors.ink,
        child: Align(
          alignment: _logoAlignment,
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (_, box) => _Opening(
                animation: _animation,
                size: math.min(box.maxWidth, box.maxHeight),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Opening extends StatelessWidget {
  _Opening({required this.animation, required this.size})
      : _sew = _part(0, 0.36, Curves.easeInOutCubic, animation),
        _spin = _part(0, 0.76, Curves.easeInOutCubic, animation),
        _gather = _part(0.46, 0.74, Curves.easeInOutCubic, animation),
        _lines = _part(0.68, 0.9, Curves.easeInOutCubic, animation),
        _name = _part(0.74, 0.94, Curves.easeOutCubic, animation);

  static Animation<double> _part(
    double begin,
    double end,
    Curve curve,
    Animation<double> parent,
  ) =>
      parent.drive(CurveTween(curve: Interval(begin, end, curve: curve)));

  final Animation<double> animation;
  final double size;
  final Animation<double> _sew;
  final Animation<double> _spin;
  final Animation<double> _gather;
  final Animation<double> _lines;
  final Animation<double> _name;

  @override
  Widget build(BuildContext context) {
    final logoWidth = size * 0.36;
    final logoScale = logoWidth / LogoPainter.grid.width;
    final orbit = size * 0.35;
    final products = [
      for (final (i, product) in AssetsData.introProducts.indexed)
        // Keeps the tinted picture ready, so only its position changes.
        RepaintBoundary(
          child: SizedBox.square(
            dimension: size * 0.19,
            child: TintedPicture(product, color: _productColors[i]),
          ),
        ),
    ];
    final name = Text(
      'Custom Craft',
      style: TextStyle(
        fontFamily: displayFont,
        fontSize: size * 0.095,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (_, __) {
        final gather = _gather.value;
        final turn = _spin.value * 1.25;
        final ringRadius =
            _mix(orbit, LogoPainter.ringRadius * logoScale, gather);
        final ringWidth =
            _mix(size * 0.007, LogoPainter.strokeWidth * logoScale, gather);
        final isLogo = gather >= 1;
        final head = _onCircle(orbit, turn + _sew.value);
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (!isLogo) ...[
              CustomPaint(
                size: Size.square(size),
                painter: StitchedRingPainter(
                  color: Colors.white,
                  radius: ringRadius,
                  strokeWidth: ringWidth,
                  turn: turn,
                  drawn: _sew.value,
                  stitchLength: _mix(0.5, 1, gather),
                ),
              ),
              if (_sew.value < 1)
                Transform.translate(
                  offset: head,
                  child: Container(
                    width: size * 0.03,
                    height: size * 0.03,
                    decoration: const BoxDecoration(
                      color: AppColors.orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              for (final (i, product) in products.indexed)
                Transform.translate(
                  offset: _onCircle(orbit * (1 - gather), turn + i / 6),
                  child: Transform.scale(
                    scale: _arrival(i) * (1 - gather),
                    child: product,
                  ),
                ),
            ],
            CustomPaint(
              size: LogoPainter.grid * logoScale,
              painter: LogoPainter(
                color: Colors.white,
                lines: _lines.value,
                ring: isLogo ? _lines.value : null,
              ),
            ),
            Transform.translate(
              offset: Offset(0, size * (0.25 + 0.05 * (1 - _name.value))),
              child: Opacity(opacity: _name.value, child: name),
            ),
          ],
        );
      },
    );
  }

  /// Each product pops up as the thread reaches its place.
  double _arrival(int i) {
    final passed = ((_sew.value - i / 6) * 4).clamp(0.0, 1.0);
    return Curves.easeOutBack.transform(passed);
  }

  static double _mix(double from, double to, double amount) =>
      from + (to - from) * amount;

  /// The point [turns] clockwise from the top of a circle.
  static Offset _onCircle(double radius, double turns) =>
      Offset.fromDirection(turns * 2 * math.pi - math.pi / 2, radius);
}
