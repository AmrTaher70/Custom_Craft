import 'dart:math' as math;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/journey/design_stage.dart';
import 'package:custom_craft/features/journey/journey_backdrop.dart';
import 'package:custom_craft/features/journey/thread_painter.dart';
import 'package:custom_craft/features/printing/print_shops_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/similar_products_screen.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A finished design, and the three things that can come next: products like it,
/// somebody who prints it, and its pictures.
class SavedDesignScreen extends StatefulWidget implements WidePage {
  const SavedDesignScreen({
    super.key,
    required this.design,
    this.onEdit,
    this.onExport,
  });

  final DesignSubject design;

  /// Goes back to the editor. Null for pictures that can no longer be edited.
  final VoidCallback? onEdit;

  /// Makes pictures of all sides. Null for designs without a 3D model.
  final VoidCallback? onExport;

  @override
  State<SavedDesignScreen> createState() => _SavedDesignScreenState();
}

class _SavedDesignScreenState extends State<SavedDesignScreen>
    with SingleTickerProviderStateMixin {
  final _camera = ValueNotifier(const StudioCamera());

  /// One slow look around when the model is there.
  late final _showing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..addListener(_look);

  void _look() => _camera.value = StudioCamera(
        yaw: math.sin(_showing.value * 2 * math.pi) * 0.5,
      );

  @override
  void dispose() {
    _showing.dispose();
    _camera.dispose();
    super.dispose();
  }

  void _show() {
    if (mounted && !isStill(context)) _showing.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: JourneyBackdrop.shade,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const JourneyBackdrop(),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      children: [
                        JourneyBack(
                          isClose: true,
                          onPressed: () => backToHome(context),
                        ),
                        const Spacer(),
                        if (widget.onEdit != null)
                          JourneyLink(label: 'Edit', onPressed: widget.onEdit!),
                      ],
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, page) => page.maxWidth > 860
                          ? Row(
                              children: [
                                Expanded(child: _stage()),
                                SizedBox(
                                  width: 460,
                                  child: Center(child: _next()),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                Expanded(child: _stage()),
                                // Leaves room for the design when the text is
                                // large.
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight: page.maxHeight * 0.64,
                                  ),
                                  child: _next(),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stage() => DesignStage(
        design: widget.design,
        camera: _camera,
        canZoom: true,
        onReady: _show,
        onTurn: _showing.stop,
      );

  Widget _next() {
    final isLarge = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final design = widget.design;
    final ways = [
      _Way(
        title: 'Find similar products',
        picture: _Ringed(design: design),
        onTap: () => openPage<void>(
          context,
          SimilarProductsScreen(design: design),
        ),
      ),
      _Way(
        title: 'Find printing services',
        picture: _CloseUp(design: design),
        onTap: () => openPage<void>(context, PrintShopsScreen(design: design)),
      ),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: const Text(
              'Create it. Discover it.\nMake it real.',
              textAlign: TextAlign.center,
              style: JourneyText.headline,
            ),
          ),
          const SizedBox(height: Gaps.l),
          if (isLarge)
            Column(spacing: 12, children: ways)
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [for (final way in ways) Expanded(child: way)],
              ),
            ),
          if (widget.onExport != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0x66FFFFFF)),
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: widget.onExport,
              icon: const Icon(Icons.download_rounded, size: 20),
              label: const Text('Export design'),
            ),
          ],
        ],
      ),
    );
  }
}

/// One of the two journeys that start here.
class _Way extends StatelessWidget {
  const _Way({
    required this.title,
    required this.picture,
    required this.onTap,
  });

  final String title;
  final Widget picture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: AppColors.page,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 118, child: picture),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Text(
                    title,
                    style: AppTextStyles.label
                        .copyWith(fontSize: 18, height: 1.15),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// The design with threads that lead out into the world.
class _Ringed extends StatelessWidget {
  const _Ringed({required this.design});

  final DesignSubject design;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.tint,
        child: CustomPaint(
          painter: const _ThreadsOut(),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Image.memory(design.image, excludeFromSemantics: true),
          ),
        ),
      );
}

class _ThreadsOut extends CustomPainter {
  const _ThreadsOut();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final thread = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = AppColors.primary;
    final radius = size.height * 0.43;
    paintSeam(
      canvas,
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      thread,
    );
    for (final turn in const [-2.75, -0.45, 0.5, 2.6]) {
      final way = Offset.fromDirection(turn);
      paintSeam(
        canvas,
        Path()
          ..moveTo(center.dx + way.dx * radius, center.dy + way.dy * radius)
          ..relativeQuadraticBezierTo(
            way.dx * 30,
            way.dy * 30 + 10,
            way.dx * size.width,
            way.dy * size.width * 0.7,
          ),
        thread,
      );
    }
  }

  @override
  bool shouldRepaint(_ThreadsOut old) => false;
}

/// The print from close by.
class _CloseUp extends StatelessWidget {
  const _CloseUp({required this.design});

  final DesignSubject design;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.stage,
        child: ClipRect(
          child: Transform.scale(
            scale: 2.1,
            alignment: const Alignment(0, -0.5),
            child: Image.memory(
              design.image,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.5),
              excludeFromSemantics: true,
            ),
          ),
        ),
      );
}
