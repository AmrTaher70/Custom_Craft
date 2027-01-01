import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/journey/journey_backdrop.dart';
import 'package:custom_craft/features/journey/thread_painter.dart';
import 'package:custom_craft/features/shopping/shop_item_card.dart';
import 'package:custom_craft/features/shopping/similar_search.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:flutter/material.dart';

/// Where things are while the search runs, in a page of [size].
class DiscoveryLayout {
  DiscoveryLayout(this.size) {
    radius = math.min(size.width / 2 - 46, size.height * 0.25);
    center = Offset(size.width / 2, math.max(radius + 76, size.height * 0.37));
    design = Rect.fromCenter(
      center: center,
      width: radius * 1.36,
      height: radius * 1.56,
    );
    thumb = math.min(radius * 0.48, 104);
  }

  final Size size;
  late final double radius;
  late final Offset center;

  /// Around the design.
  late final Rect design;

  /// The side of the photos on the ring.
  late final double thumb;

  static const mostThumbs = 6;

  Offset pointOf(int i, int count) =>
      center +
      Offset.fromDirection(
        -math.pi / 2 + math.pi / 6 + i * 2 * math.pi / count,
        radius,
      );

  Rect thumbOf(int i, int count) => Rect.fromCenter(
        center: pointOf(i, count),
        width: thumb,
        height: thumb,
      );
}

/// The words for [stage]. They name what really happens then.
String stageText(SearchStage stage, SimilarSearch search, String country) =>
    switch (stage) {
      SearchStage.preparing => 'Analyzing your design',
      SearchStage.understanding => 'Understanding colors and patterns',
      SearchStage.searching => search.filters.shipsHere
          ? 'Searching stores that deliver to $country'
          : 'Searching available stores',
      SearchStage.comparing =>
        'Comparing ${search.comparing} product photos with your design',
      SearchStage.receiving => 'Bringing in what was found',
    };

/// What is drawn around the design during the search. The design itself belongs
/// to the page, because it stays when this goes.
class DiscoveryScene extends StatefulWidget {
  const DiscoveryScene({
    super.key,
    required this.layout,
    required this.stage,
    required this.found,
    required this.arrived,
    required this.opacity,
  });

  final DiscoveryLayout layout;

  /// The last one, when the search has just ended.
  final SearchStage stage;

  /// The products on the ring.
  final List<ShopItem> found;

  /// Those of [found] whose photo is there, by their place in the list.
  final Set<int> arrived;
  final double opacity;

  @override
  State<DiscoveryScene> createState() => _DiscoverySceneState();
}

class _DiscoverySceneState extends State<DiscoveryScene>
    with TickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  /// One for each place on the ring.
  late final _threads = [
    for (var i = 0; i < DiscoveryLayout.mostThumbs; i++)
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 520),
      ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (isStill(context)) {
      _time.stop();
    } else if (!_time.isAnimating) {
      _time.repeat();
    }
    _follow();
  }

  @override
  void didUpdateWidget(DiscoveryScene old) {
    super.didUpdateWidget(old);
    _follow();
  }

  void _follow() {
    for (final (i, thread) in _threads.indexed) {
      if (!widget.arrived.contains(i)) {
        thread.value = 0;
      } else if (thread.isDismissed) {
        isStill(context) ? thread.value = 1 : thread.forward();
      }
    }
  }

  @override
  void dispose() {
    _time.dispose();
    for (final thread in _threads) {
      thread.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final count = widget.found.length;
    return IgnorePointer(
      child: TweenAnimationBuilder(
        tween: Tween<double>(
          begin: 0,
          end: (widget.stage.index + 1) / SearchStage.values.length,
        ),
        duration: Duration(milliseconds: isStill(context) ? 0 : 700),
        curve: Curves.easeOutCubic,
        builder: (_, sewn, __) => ListenableBuilder(
          listenable: Listenable.merge(_threads),
          builder: (_, __) => Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: DiscoveryPainter(
                    center: layout.center,
                    radius: layout.radius,
                    time: _time,
                    sewn: sewn,
                    isScanning: !isStill(context) &&
                        const {
                          SearchStage.preparing,
                          SearchStage.understanding,
                          SearchStage.comparing,
                        }.contains(widget.stage),
                    scanned: layout.design.inflate(6),
                    opacity: widget.opacity,
                    ends: [
                      for (var i = 0; i < count; i++)
                        ThreadEnd(
                          layout.pointOf(i, count),
                          Curves.easeInOut.transform(
                            math.min(1, _threads[i].value * 1.5),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              for (var i = 0; i < count; i++)
                if (_threads[i].value > 0.4 && widget.opacity == 1)
                  Positioned.fromRect(
                    rect: layout.thumbOf(i, count),
                    child: Transform.scale(
                      scale: Curves.easeOutCubic.transform(
                        ((_threads[i].value - 0.4) / 0.6).clamp(0, 1),
                      ),
                      child: FoundThumb(item: widget.found[i]),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A product on its way from the search to the gallery.
class FoundThumb extends StatelessWidget {
  const FoundThumb({super.key, required this.item, this.radius = 16});

  final ShopItem item;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ShopPhoto(item: item),
      );
}

/// What the app has understood so far, from the design itself and the AI.
class Understood extends StatelessWidget {
  const Understood({super.key, required this.colors, required this.graphic});

  final List<Color> colors;

  /// In the words of the AI, or empty.
  final String graphic;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final color in colors)
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white54),
              ),
            ),
          if (graphic.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                graphic,
                style: JourneyText.small.copyWith(color: AppColors.mint),
              ),
            ),
        ],
      );
}
