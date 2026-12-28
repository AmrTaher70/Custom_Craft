import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/size_guide.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';

// What can be chosen about a product. The product page and the studio both
// show these, and each change is on the 3D model at once.

/// Black or white, whichever can be seen on [background].
Color readableOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.light
        ? AppColors.ink
        : Colors.white;

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.studio,
    required this.builder,
    this.action,
  });

  final String title;
  final StudioController studio;
  final Widget Function(StudioModel model) builder;
  final Widget? action;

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
          listenable: studio.model,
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
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 128,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: styles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => SizedBox(
                width: 104,
                child: AppCard(
                  isSelected: styles[i].id == studio.style.id,
                  onTap: () => studio.changeStyle(styles[i]),
                  child: Padding(
                    padding: const EdgeInsets.all(Gaps.s),
                    child: Column(
                      children: [
                        Expanded(child: Image.asset(styles[i].picture)),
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
          Text(studio.style.note, style: AppTextStyles.small),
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
                _Swatch(
                  color: color,
                  isSelected: color == model.design.color,
                  onTap: () => model.setColor(color),
                ),
            ],
          ),
          const SizedBox(height: Gaps.m),
          ColorPickerButton(
            label: 'Any Color',
            color: model.design.color,
            onChanged: model.setColor,
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Product color ${colorToHex(color)}',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 44,
          height: 44,
          padding: EdgeInsets.all(isSelected ? 4 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: isSelected ? 2 : 1,
              color: isSelected ? AppColors.primary : AppColors.divider,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(color: Colors.black12),
            ),
            child: isSelected
                ? Icon(Icons.check_rounded, color: readableOn(color), size: 18)
                : null,
          ),
        ),
      ),
    );
  }
}

class FabricOptions extends StatelessWidget {
  const FabricOptions({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    return _Option(
      title: 'Fabric',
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
          const Text(
            'Shows how the fabric looks. The print shop decides which '
            'materials it can offer.',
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
