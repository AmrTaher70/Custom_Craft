import 'package:custom_craft/studio/library/library.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Shows [item] in [color], sharp at any size.
class LibraryPicture extends StatelessWidget {
  const LibraryPicture(this.item, {super.key, required this.color});

  final LibraryItem item;
  final Color color;

  @override
  Widget build(BuildContext context) => switch (item) {
        ShapeItem(:final draw) => AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(painter: _ShapePainter(draw, color)),
          ),
        IconItem(:final svg) => SvgPicture.string(
            svg,
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
          ),
      };
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.draw, this.color);

  final void Function(Canvas canvas, Color color) draw;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      // Some pieces are cut out, which must not cut the page behind.
      ..saveLayer(Offset.zero & size, Paint())
      ..scale(size.width, size.height);
    draw(canvas, color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.draw != draw || old.color != color;
}
