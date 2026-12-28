import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

Future<void> showSizeGuide(BuildContext context, StudioController studio) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.85,
        child: SizeGuide(
          catalog: studio.catalog,
          product: studio.product,
          style: studio.style,
        ),
      ),
    );

/// Measurements for each size, and how the fits of a product differ.
class SizeGuide extends StatelessWidget {
  const SizeGuide({
    super.key,
    required this.catalog,
    required this.product,
    required this.style,
  });

  final Catalog catalog;
  final Product product;
  final ProductStyle style;

  @override
  Widget build(BuildContext context) {
    final isMeasured = product.sizes.every(
      (size) => product.measures.keys.every(
        (measure) => style.measurements[size]?[measure] != null,
      ),
    );
    // One style for each fit.
    final fits = {
      for (final other in product.styles.reversed) other.fit: other,
    };
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const ToolAppBar(title: 'Size guide'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gaps.m, 0, Gaps.m, Gaps.xl),
        children: [
          Text(
            '${product.name}, ${style.name}',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: Gaps.s),
          if (!isMeasured) ...[
            const _Placeholder(),
            const SizedBox(height: 12),
          ],
          _Table(product: product, style: style),
          const SizedBox(height: Gaps.s),
          const Text(
            'In centimetres, measured on a product that lies flat.',
            style: AppTextStyles.small,
          ),
          if (fits.length > 1) ...[
            const SizedBox(height: Gaps.l),
            const Text('Compare the fits', style: AppTextStyles.sectionTitle),
            const SizedBox(height: Gaps.s),
            _FitComparison(catalog: catalog, styles: fits.values.toList()),
          ],
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xffFDF1DC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 20, color: AppColors.icon),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Placeholder: the real product has not been measured yet, so '
              'there are no numbers to show.',
              style: TextStyle(fontSize: 14, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.product, required this.style});

  final Product product;
  final ProductStyle style;

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, {bool isBold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: isBold ? AppTextStyles.label : AppTextStyles.small,
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Table(
        border: const TableBorder(
          horizontalInside: BorderSide(color: AppColors.divider),
        ),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              cell('Size', isBold: true),
              for (final name in product.measures.values)
                cell(name, isBold: true),
            ],
          ),
          for (final size in product.sizes)
            TableRow(
              children: [
                cell(size, isBold: true),
                for (final measure in product.measures.keys)
                  cell(
                    switch (style.measurements[size]?[measure]) {
                      final centimetres? => '$centimetres',
                      null => 'To add',
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The outlines of the 3D models on top of each other.
class _FitComparison extends StatefulWidget {
  const _FitComparison({required this.catalog, required this.styles});

  final Catalog catalog;
  final List<ProductStyle> styles;

  @override
  State<_FitComparison> createState() => _FitComparisonState();
}

class _FitComparisonState extends State<_FitComparison> {
  static const _shades = [AppColors.mint, AppColors.sky, AppColors.ink];

  late final Future<List<(ProductStyle, Garment)>> _garments = () async {
    final garments = [
      for (final style in widget.styles)
        (style, await widget.catalog.garment(style)),
    ];
    return garments..sort((a, b) => _width(b.$2).compareTo(_width(a.$2)));
  }();

  /// Around the waist, where the fits differ most, without the sleeves.
  static double _width(Garment garment) {
    final front = garment.partIndexOf('front');
    if (front < 0) return garment.max.x - garment.min.x;
    final positions = garment.printableParts[front].positions;
    var width = 0.0;
    for (var i = 0; i < positions.length; i += 3) {
      if (positions[i + 1].abs() > 0.05) continue;
      width = math.max(width, positions[i].abs());
    }
    return width;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _garments,
      builder: (_, snapshot) {
        final garments = snapshot.data;
        if (garments == null) return const SizedBox(height: 260);
        return Column(
          children: [
            Container(
              height: 260,
              width: double.infinity,
              padding: const EdgeInsets.all(Gaps.m),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.divider),
              ),
              child: CustomPaint(
                painter: _FitPainter([
                  for (final (i, (_, garment)) in garments.indexed)
                    (garment, _shades[i]),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: Gaps.m,
              children: [
                for (final (i, (style, _)) in garments.indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 14, color: _shades[i]),
                      const SizedBox(width: 6),
                      Text(style.fit),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: Gaps.s),
            const Text(
              'The 3D models from the front, to see how the shapes differ. '
              'This is not a measurement.',
              textAlign: TextAlign.center,
              style: AppTextStyles.small,
            ),
          ],
        );
      },
    );
  }
}

class _FitPainter extends CustomPainter {
  _FitPainter(this.garments);

  /// The widest first.
  final List<(Garment, Color)> garments;

  @override
  void paint(Canvas canvas, Size size) {
    final (width, height) = garments.fold((0.0, 0.0), (most, item) {
      final size = item.$1.max - item.$1.min;
      return (math.max(most.$1, size.x), math.max(most.$2, size.y));
    });
    final scale = math.min(size.width / width, size.height / height);
    for (final (garment, color) in garments) {
      for (final part in garment.parts) {
        final p = part.positions;
        final flat = Float32List(p.length ~/ 3 * 2);
        for (var i = 0; i < p.length ~/ 3; i++) {
          flat[i * 2] = size.width / 2 + p[i * 3] * scale;
          // All hang from the same height.
          flat[i * 2 + 1] = (garment.max.y - p[i * 3 + 1]) * scale;
        }
        canvas.drawVertices(
          ui.Vertices.raw(ui.VertexMode.triangles, flat, indices: part.indices),
          BlendMode.src,
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FitPainter old) => false;
}
