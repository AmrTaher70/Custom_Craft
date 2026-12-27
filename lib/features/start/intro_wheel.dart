import 'dart:math' as math;

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/start/intro_artwork.dart';
import 'package:custom_craft/widgets/stitched_ring.dart';
import 'package:custom_craft/widgets/tinted_picture.dart';
import 'package:flutter/material.dart';

/// The pictures of the introduction, mounted on one big wheel.
///
/// Changing the page turns the wheel, so pictures leave and arrive along a
/// curve. Inside each picture, things move around a circle as well.
class IntroWheel extends StatelessWidget {
  const IntroWheel({super.key, required this.position, required this.loop});

  static const _angleBetweenPages = 50 * math.pi / 180;

  /// The scroll position in pages.
  final double position;

  /// Repeats from 0 to 1 and drives the movement inside the pictures.
  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    final scenes = [
      _ColorScene(loop: loop),
      _AiScene(loop: loop),
      _SimilarScene(loop: loop),
    ];
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (_, box) {
          final wheelRadius = box.maxWidth * 1.15;
          final size = math.min(box.maxWidth * 0.76, box.maxHeight * 0.8);
          return ClipRect(
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (final (i, scene) in scenes.indexed)
                  if ((i - position).abs() < 1)
                    _onWheel(
                      angle: (i - position) * _angleBetweenPages,
                      radius: wheelRadius,
                      child: SizedBox.square(dimension: size, child: scene),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Turns [child] around the middle of the wheel, which is [radius] below it.
  static Widget _onWheel({
    required double angle,
    required double radius,
    required Widget child,
  }) =>
      Transform.rotate(
        angle: angle,
        origin: Offset(0, radius),
        child: child,
      );
}

/// A light disc with a stitched edge, holding a picture of [size] pixels.
class _Scene extends StatelessWidget {
  const _Scene({required this.loop, required this.builder});

  final Animation<double> loop;
  final List<Widget> Function(double time, double size) builder;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (_, box) => AnimatedBuilder(
          animation: loop,
          builder: (_, __) => Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Color(0x99FFFFFF),
                    shape: BoxShape.circle,
                  ),
                  child: CustomPaint(
                    painter: StitchedRingPainter(
                      color: AppColors.ink,
                      strokeWidth: 2,
                      stitches: 60,
                      turn: loop.value,
                    ),
                  ),
                ),
              ),
              ...builder(loop.value, box.maxWidth),
            ],
          ),
        ),
      ),
    );
  }
}

/// Swatches ride around the hoodie, which takes the color of the top one.
class _ColorScene extends StatelessWidget {
  const _ColorScene({required this.loop});

  static const _colors = [
    AppColors.orange,
    AppColors.sky,
    AppColors.red,
    AppColors.yellow,
    AppColors.primary,
    AppColors.mint,
  ];

  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    return _Scene(
      loop: loop,
      builder: (time, size) {
        final step = _steps(time, _colors.length);
        final current = step.floor() % _colors.length;
        final next = (current + 1) % _colors.length;
        return [
          SizedBox.square(
            dimension: size * 0.7,
            child: TintedPicture(
              AssetsData.introHoodie,
              color: Color.lerp(_colors[current], _colors[next], step % 1),
            ),
          ),
          Transform.translate(
            offset: Offset(0, size * 0.005),
            child: _Rocket(size: size * 0.17),
          ),
          for (final (i, color) in _colors.indexed)
            _swatch(color, (i - step) / _colors.length, size),
        ];
      },
    );
  }

  Widget _swatch(Color color, double turns, double size) {
    final scale = 1 + 0.55 * _closeness(turns, 1 / _colors.length);
    final diameter = size * 0.115 * scale;
    return Transform.translate(
      offset: _onCircle(size / 2, turns),
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
        ),
      ),
    );
  }
}

/// An idea is typed, a thread runs around while AI works, and the picture
/// opens on the shirt.
class _AiScene extends StatelessWidget {
  const _AiScene({required this.loop});

  static const _ideas = [
    (text: 'a ringed planet at dusk', artwork: IntroArtwork.planet),
    (text: 'the sun over blue waves', artwork: IntroArtwork.waves),
  ];

  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    return _Scene(
      loop: loop,
      builder: (time, size) {
        final progress = time * _ideas.length;
        final idea = _ideas[progress.floor() % _ideas.length];
        final part = progress % 1;
        final typed = _between(part, 0.04, 0.3, Curves.linear);
        final working = _between(part, 0.3, 0.56, Curves.easeInOutCubic);
        final shown = _between(part, 0.5, 0.64, Curves.easeOutCubic) *
            (1 - _between(part, 0.94, 1, Curves.easeInCubic));
        final artworkSize = size * 0.31;
        return [
          SizedBox.square(
            dimension: size * 0.8,
            child: const TintedPicture(
              AssetsData.introTshirt,
              color: AppColors.primary,
            ),
          ),
          if (shown > 0)
            Transform.translate(
              offset: Offset(0, -size * 0.06),
              child: Transform.scale(
                scale: shown,
                child: CustomPaint(
                  size: Size.square(artworkSize),
                  painter: IntroArtworkPainter(idea.artwork),
                ),
              ),
            ),
          if (working > 0 && working < 1)
            Transform.translate(
              offset: _onCircle(size / 2, working),
              child: Container(
                width: size * 0.09,
                height: size * 0.09,
                decoration: const BoxDecoration(
                  color: AppColors.orange,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome,
                  size: size * 0.055,
                  color: Colors.white,
                ),
              ),
            ),
          Transform.translate(
            offset: Offset(0, size * 0.36),
            child: _prompt(idea.text, typed, size),
          ),
        ];
      },
    );
  }

  Widget _prompt(String text, double typed, double size) {
    final style = TextStyle(
      fontFamily: displayFont,
      fontSize: size * 0.058,
      fontWeight: FontWeight.w600,
      color: AppColors.ink,
    );
    return Container(
      width: size * 0.84,
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.05,
        vertical: size * 0.038,
      ),
      decoration: const ShapeDecoration(
        color: Colors.white,
        shape: StadiumBorder(),
        shadows: [
          BoxShadow(
            color: Color(0x261E454E),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: size * 0.07, color: AppColors.orange),
          SizedBox(width: size * 0.03),
          Expanded(
            child: Text(
              '${text.substring(0, (text.length * typed).round())}'
              '${typed < 1 ? '|' : ''}',
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

/// Products pass under a magnifying glass one by one.
class _SimilarScene extends StatelessWidget {
  const _SimilarScene({required this.loop});

  static const _lensPosition = 0.125;
  static const _products = [
    (AssetsData.introLongSleeve, AppColors.red),
    (AssetsData.introBag, AppColors.orange),
    (AssetsData.introTshirt, AppColors.yellow),
    (AssetsData.introCover, AppColors.red),
    (AssetsData.introBodysuit, AppColors.orange),
    (AssetsData.introHoodie, AppColors.yellow),
  ];

  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    return _Scene(
      loop: loop,
      builder: (time, size) {
        final step = _steps(time, _products.length);
        final lens = _onCircle(size * 0.43, _lensPosition);
        return [
          SizedBox.square(
            dimension: size * 0.46,
            child: const TintedPicture(
              AssetsData.introHoodie,
              color: AppColors.red,
            ),
          ),
          _Rocket(size: size * 0.115),
          Transform.translate(
            offset: lens,
            child: CustomPaint(
              size: Size.square(size * 0.36),
              painter: const _LensPainter(isGlass: true),
            ),
          ),
          for (final (i, (picture, color)) in _products.indexed)
            _product(
              picture,
              color,
              _lensPosition + (i - step) / _products.length,
              size,
            ),
          Transform.translate(
            offset: lens,
            child: CustomPaint(
              size: Size.square(size * 0.36),
              painter: const _LensPainter(isGlass: false),
            ),
          ),
        ];
      },
    );
  }

  Widget _product(String picture, Color color, double turns, double size) {
    final focus = _closeness(turns - _lensPosition, 1 / _products.length);
    return Transform.translate(
      offset: _onCircle(size * 0.43, turns),
      child: Transform.scale(
        scale: 0.6 + 0.4 * focus,
        child: SizedBox.square(
          dimension: size * 0.22,
          child: TintedPicture(picture, color: color),
        ),
      ),
    );
  }
}

class _LensPainter extends CustomPainter {
  const _LensPainter({required this.isGlass});

  /// The glass lies under the products, and the frame above them.
  final bool isGlass;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    if (isGlass) {
      canvas.drawCircle(center, radius, Paint()..color = Colors.white);
      return;
    }
    final frame = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.06;
    final outwards = Offset.fromDirection(-math.pi / 4);
    canvas
      ..drawCircle(center, radius, frame)
      ..drawLine(
        center + outwards * (radius * 1.12),
        center + outwards * (radius * 1.45),
        frame..strokeWidth = size.width * 0.11,
      );
  }

  @override
  bool shouldRepaint(_LensPainter old) => old.isGlass != isGlass;
}

class _Rocket extends StatelessWidget {
  const _Rocket({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        child: Image.asset(AssetsData.rocket),
      ),
    );
  }
}

/// Counts from 0 to [count] over [time], resting on every whole number.
double _steps(double time, int count) {
  final position = time * count;
  return position.floor() + _between(position % 1, 0.5, 1, Curves.easeInOut);
}

/// How far [value] is between [begin] and [end], from 0 to 1.
double _between(double value, double begin, double end, Curve curve) =>
    curve.transform(((value - begin) / (end - begin)).clamp(0.0, 1.0));

/// 1 when [turns] is a whole number, falling to 0 at [reach] away from it.
double _closeness(double turns, double reach) {
  final distance = (turns - turns.round()).abs();
  return Curves.easeInOut.transform((1 - distance / reach).clamp(0.0, 1.0));
}

/// The point [turns] clockwise from the top of a circle.
Offset _onCircle(double radius, double turns) =>
    Offset.fromDirection(turns * 2 * math.pi - math.pi / 2, radius);
