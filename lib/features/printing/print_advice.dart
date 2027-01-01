import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/painting.dart';

/// How many pieces somebody wants.
enum Amount {
  few('1 to 10'),
  some('11 to 50'),
  many('More than 50');

  const Amount(this.label);

  final String label;
}

enum Fit { good, possible, poor }

/// Whether a way of printing suits a design. It is a suggestion from general
/// rules. Only a print shop knows what its machines can do.
class PrintAdvice {
  const PrintAdvice(this.method, this.fit, this.reason);

  final PrintMethod method;
  final Fit fit;
  final String reason;
}

/// What the rules below look at.
class _Facts {
  _Facts(DesignDocument design, this.product)
      : isLight = design.color.computeLuminance() > 0.6,
        isPolyester = design.fabric == 'polyester' {
    for (final element in design.elements) {
      if (!element.visible) continue;
      if (element.width > widest) widest = element.width;
      if (element.opacity < 1 ||
          element.effects.shadow != null ||
          element.effects.gradient != null) {
        hasShades = true;
      }
      if (element.effects.border case final border? when border.width > 0) {
        colors.add(border.color);
      }
      switch (element.content) {
        case ImageContent():
          hasPhoto = true;
        case TextContent(:final color) || PictureContent(:final color):
          colors.add(color);
        case QrContent(:final color, :final background):
          colors.addAll([color, if (background != null) background]);
        case DrawingContent(:final strokes):
          colors.addAll([for (final stroke in strokes) stroke.color]);
      }
    }
  }

  final Product product;
  final bool isLight;
  final bool isPolyester;
  final Set<Color> colors = {};
  bool hasPhoto = false;

  /// Colours that fade, which single inks cannot print.
  bool hasShades = false;
  double widest = 0;

  bool get hasManyColors => hasPhoto || hasShades || colors.length > 4;

  String get count =>
      colors.length == 1 ? 'one color' : '${colors.length} colors';
}

/// The ways of printing for [design], the best first.
List<PrintAdvice> adviseOn(
  DesignDocument design,
  Product product,
  Amount amount,
) {
  final facts = _Facts(design, product);
  final advice = product.isCloth
      ? _forCloth(facts, amount)
      : [
          const PrintAdvice(
            PrintMethod.uv,
            Fit.good,
            'Prints photos and any color on hard covers, light or dark.',
          ),
          PrintAdvice(
            PrintMethod.sublimation,
            facts.isLight ? Fit.possible : Fit.poor,
            facts.isLight
                ? 'Only on covers with a special coating. Ask for them.'
                : 'Only works on white or light covers.',
          ),
        ];
  return [
    for (final fit in Fit.values) ...advice.where((one) => one.fit == fit),
  ];
}

List<PrintAdvice> _forCloth(_Facts facts, Amount amount) {
  final isMany = amount == Amount.many;
  final isSmall = facts.widest <= 0.12;
  return [
    if (!facts.hasManyColors)
      PrintAdvice(
        PrintMethod.screen,
        isMany
            ? Fit.good
            : amount == Amount.some
                ? Fit.possible
                : Fit.poor,
        isMany
            ? 'Your design has ${facts.count}. Each needs its own screen, '
                'which pays off for many pieces.'
            : 'Each color needs its own screen, so a few pieces cost a lot.',
      )
    else
      const PrintAdvice(
        PrintMethod.screen,
        Fit.poor,
        'Photos, fading colors and many colors are hard to print this way.',
      ),
    PrintAdvice(
      PrintMethod.dtf,
      isMany && !facts.hasManyColors ? Fit.possible : Fit.good,
      'Takes photos and any number of colors, on light and dark cloth. Large '
      'areas feel like a thin film.',
    ),
    if (facts.isPolyester)
      const PrintAdvice(
        PrintMethod.dtg,
        Fit.poor,
        'Made for cotton. The ink holds badly on polyester.',
      )
    else
      PrintAdvice(
        PrintMethod.dtg,
        isMany ? Fit.possible : Fit.good,
        'Soft prints with photos and fine shades on cotton.'
        '${facts.isLight ? '' : ' Dark cloth needs a white layer first.'}',
      ),
    if (facts.isPolyester && facts.isLight)
      const PrintAdvice(
        PrintMethod.sublimation,
        Fit.good,
        'Colors go into light polyester and cannot be felt.',
      )
    else
      PrintAdvice(
        PrintMethod.sublimation,
        Fit.poor,
        facts.isPolyester
            ? 'Cannot print on dark cloth.'
            : 'Needs light polyester, not cotton.',
      ),
    if (facts.hasManyColors || !isSmall)
      PrintAdvice(
        PrintMethod.embroidery,
        Fit.poor,
        facts.hasManyColors
            ? 'Thread cannot show photos or fading colors.'
            : 'Best for small logos. Large areas become stiff and expensive.',
      )
    else
      const PrintAdvice(
        PrintMethod.embroidery,
        Fit.possible,
        'Lasts long and suits small logos. Very thin lines get lost.',
      ),
    if (!facts.hasManyColors && facts.colors.length <= 2)
      PrintAdvice(
        PrintMethod.vinyl,
        isMany ? Fit.poor : Fit.possible,
        isMany
            ? 'Each piece is cut by hand, which takes long for many.'
            : 'For simple shapes and names in one or two colors.',
      ),
  ];
}
