import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/journey/thread_painter.dart';
import 'package:custom_craft/features/printing/shop_words.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:flutter/material.dart';

/// The shops around a place, each in its true direction and distance, and the
/// one that was touched. There are no streets on it; directions open a real map.
class ShopsAround extends StatefulWidget {
  const ShopsAround({
    super.key,
    required this.shops,
    required this.latitude,
    required this.longitude,
    required this.middle,
    required this.onOpen,
  });

  /// With a known place. Those that tell about themselves are drawn larger.
  final List<NearbyShop> shops;
  final double latitude;
  final double longitude;

  /// What is in the middle, such as "You" or "Cairo".
  final String middle;
  final void Function(NearbyShop near) onOpen;

  @override
  State<ShopsAround> createState() => _ShopsAroundState();
}

class _ShopsAroundState extends State<ShopsAround> {
  static const _reaches = [3.0, 10.0, 25.0];

  double _reach = 10;
  NearbyShop? _chosen;

  /// From the middle, in kilometres to the east and the south.
  Offset _wayTo(NearbyShop near) => Offset(
        (near.shop.longitude - widget.longitude) *
            111.32 *
            math.cos(widget.latitude * math.pi / 180),
        (widget.latitude - near.shop.latitude) * 110.57,
      );

  List<NearbyShop> get _seen => [
        for (final near in widget.shops)
          if (near.kilometres <= _reach) near,
      ];

  void _touch(Offset at, Size size) {
    final scale = _AroundPainter.radiusOf(size) / _reach;
    NearbyShop? nearest;
    // Fingers are not exact.
    var least = 30.0;
    for (final near in _seen) {
      final away =
          (size.center(Offset.zero) + _wayTo(near) * scale - at).distance;
      if (away < least) (nearest, least) = (near, away);
    }
    setState(() => _chosen = nearest);
  }

  @override
  Widget build(BuildContext context) {
    final seen = _seen;
    final chosen = _chosen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (_, box) => Semantics(
              label: '${seen.length} print shops within ${_reach.round()} km '
                  'of ${widget.middle}. The list has their names.',
              child: GestureDetector(
                onTapUp: (tap) => _touch(tap.localPosition, box.biggest),
                child: CustomPaint(
                  painter: _AroundPainter(
                    points: [
                      for (final near in seen)
                        (
                          at: _wayTo(near),
                          isKnown: near.shop.facts != null,
                          isChosen: near == chosen,
                        ),
                    ],
                    reach: _reach,
                    middle: widget.middle,
                    font: DefaultTextStyle.of(context).style.fontFamily,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Gaps.m),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Gaps.s,
          runSpacing: Gaps.s,
          children: [
            for (final reach in _reaches)
              ChoiceChip(
                label: Text('${reach.round()} km'),
                selected: reach == _reach,
                onSelected: (_) => setState(() {
                  _reach = reach;
                  _chosen = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: Gaps.s),
        if (chosen == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              seen.isEmpty
                  ? 'No shop with an exact place this close.'
                  : 'Touch a point to see which shop it is.',
              textAlign: TextAlign.center,
              style: AppTextStyles.small,
            ),
          )
        else
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(chosen.shop.name, style: AppTextStyles.label),
            subtitle: Text(
              '${distanceLabel(chosen.kilometres)} away',
              style: AppTextStyles.small,
            ),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () => widget.onOpen(chosen),
          ),
      ],
    );
  }
}

typedef _Point = ({Offset at, bool isKnown, bool isChosen});

class _AroundPainter extends CustomPainter {
  _AroundPainter({
    required this.points,
    required this.reach,
    required this.middle,
    required this.font,
  });

  final List<_Point> points;
  final double reach;
  final String middle;
  final String? font;

  static double radiusOf(Size size) => size.shortestSide / 2 - 14;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = radiusOf(size);
    final thread = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffA9C3C7);
    canvas.drawCircle(center, radius, Paint()..color = AppColors.stage);
    for (final part in const [1 / 3, 2 / 3, 1.0]) {
      paintSeam(
        canvas,
        Path()..addOval(Rect.fromCircle(center: center, radius: radius * part)),
        thread,
        stitch: 6,
      );
    }
    for (final point in points) {
      final at = center + point.at * (radius / reach);
      if (point.isChosen) {
        paintSeam(
          canvas,
          Path()
            ..moveTo(center.dx, center.dy)
            ..lineTo(at.dx, at.dy),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = AppColors.primary,
        );
      }
      final size = point.isChosen
          ? 9.0
          : point.isKnown
              ? 7.0
              : 4.0;
      canvas
        ..drawCircle(at, size + 1.5, Paint()..color = Colors.white)
        ..drawCircle(
          at,
          size,
          Paint()
            ..color = point.isChosen
                ? AppColors.orange
                : point.isKnown
                    ? AppColors.ink
                    : AppColors.primary.withValues(alpha: 0.75),
        );
    }
    canvas
      ..drawCircle(center, 8, Paint()..color = Colors.white)
      ..drawCircle(center, 5.5, Paint()..color = AppColors.red);
    _write(canvas, middle, center + const Offset(0, 12), AppColors.ink);
    _write(
      canvas,
      '${reach.round()} km',
      center + Offset(0, radius - 24),
      AppColors.mutedText,
    );
  }

  void _write(Canvas canvas, String text, Offset top, Color color) {
    final words = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: font,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
          background: Paint()..color = AppColors.stage.withValues(alpha: 0.85),
        ),
      ),
    )..layout();
    words
      ..paint(canvas, top - Offset(words.width / 2, 0))
      ..dispose();
  }

  @override
  bool shouldRepaint(_AroundPainter old) => true;
}
