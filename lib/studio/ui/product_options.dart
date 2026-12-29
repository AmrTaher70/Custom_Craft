import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/size_guide.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:custom_craft/widgets/product_picture.dart';
import 'package:flutter/material.dart';

// What can be chosen about a product. The product page and the studio both
// show these, and each change is on the 3D model at once.

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.studio,
    required this.builder,
    this.action,
    this.listenable,
  });

  final String title;
  final StudioController studio;
  final Widget Function(StudioModel model) builder;
  final Widget? action;

  /// What [builder] depends on, when that is more than the design.
  final Listenable? listenable;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(child: Text(title, style: AppTextStyles.label)),
              if (action != null) action!,
            ],
          ),
        ),
        ListenableBuilder(
          listenable: listenable ?? studio.model,
          builder: (_, __) => builder(studio.model),
        ),
        const SizedBox(height: Gaps.s),
      ],
    );
  }
}

class StyleOptions extends StatelessWidget {
  const StyleOptions({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    final styles = studio.product.styles;
    if (styles.length < 2) return const SizedBox.shrink();
    return _Option(
      title: 'Style',
      studio: studio,
      listenable: Listenable.merge([studio, studio.model]),
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: styles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => SizedBox(
                width: 91,
                child: AppCard(
                  isSelected: styles[i].id == studio.chosenStyle,
                  onTap: () => studio.changeStyle(styles[i]),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      children: [
                        Expanded(child: ProductPicture(styles[i].picture)),
                        const SizedBox(height: 6),
                        Text(
                          styles[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.icon,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Gaps.s),
          Text(studio.product.style(studio.chosenStyle).note,
              style: AppTextStyles.small),
        ],
      ),
    );
  }
}

class ColorOptions extends StatelessWidget {
  const ColorOptions({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    return _Option(
      title: 'Colors',
      studio: studio,
      builder: (model) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final color in studio.product.colors)
                ColorSwatchButton(
                  color: color,
                  label: 'Product color ${colorToHex(color)}',
                  isSelected: color == model.design.color,
                  onTap: () => model.setColor(color),
                ),
            ],
          ),
          const SizedBox(height: Gaps.m),
          ColorPickerButton(
            label: 'Any color',
            color: model.design.color,
            onChanged: model.setColor,
          ),
        ],
      ),
    );
  }
}

class FabricOptions extends StatelessWidget {
  const FabricOptions({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    if (studio.product.fabrics.length < 2) return const SizedBox.shrink();
    return _Option(
      title: studio.product.fabricTitle,
      studio: studio,
      builder: (model) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Gaps.s,
            runSpacing: Gaps.s,
            children: [
              for (final fabric in studio.product.fabrics)
                ChoiceChip(
                  label: Text(fabric.name),
                  selected: fabric.id == model.design.fabric,
                  onSelected: (_) => model.setFabric(fabric.id),
                ),
            ],
          ),
          const SizedBox(height: Gaps.s),
          Text(
            'Shows how the ${studio.product.fabricTitle.toLowerCase()} looks. '
            'The print shop decides which materials it can offer.',
            style: AppTextStyles.small,
          ),
        ],
      ),
    );
  }
}

class SizeOptions extends StatelessWidget {
  const SizeOptions({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    if (studio.product.sizes.isEmpty) return const SizedBox.shrink();
    return _Option(
      title: 'Size',
      studio: studio,
      action: TextButton.icon(
        onPressed: () => showSizeGuide(context, studio),
        icon: const Icon(Icons.straighten_rounded, size: 18),
        label: const Text('Size guide'),
      ),
      builder: (model) => Wrap(
        spacing: Gaps.s,
        runSpacing: Gaps.s,
        children: [
          for (final size in studio.product.sizes)
            ChoiceChip(
              label: Text(size),
              selected: size == model.design.size,
              onSelected: (_) => model.setSize(size),
            ),
        ],
      ),
    );
  }
}
