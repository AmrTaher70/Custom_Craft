import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/alignment.dart';
import 'package:custom_craft/studio/surface/photo_colors.dart';
import 'package:custom_craft/studio/ui/background_sheet.dart';
import 'package:custom_craft/studio/ui/crop_sheet.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/tool_sheet.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _Page {
  arrange('Arrange'),
  photo('Photo'),
  effects('Effects'),
  pattern('Pattern');

  const _Page(this.label);

  final String label;
}

/// Everything that is not needed for every element, one page at a time.
class AdjustSheet extends StatefulWidget {
  const AdjustSheet({super.key, required this.studio});

  final StudioController studio;

  @override
  State<AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<AdjustSheet> {
  _Page _page = _Page.arrange;

  StudioController get _studio => widget.studio;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _studio.model,
      builder: (context, _) {
        final selection = _studio.model.selection;
        final element = _studio.model.selected;
        if (element == null) return const SizedBox.shrink();
        final isGroup = selection.length > 1;
        final pages = [
          _Page.arrange,
          if (!isGroup) ...[
            if (element.content is ImageContent) _Page.photo,
            _Page.effects,
            _Page.pattern,
          ],
        ];
        final page = pages.contains(_page) ? _page : _Page.arrange;
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: ToolAppBar(
            title: isGroup ? 'Adjust group' : 'Adjust',
            onDone: () => Navigator.pop(context),
          ),
          body: Column(
            children: [
              if (pages.length > 1)
                SegmentedButton<_Page>(
                  showSelectedIcon: false,
                  segments: [
                    for (final page in pages)
                      ButtonSegment(
                        value: page,
                        label: Text(page.label, softWrap: false),
                      ),
                  ],
                  selected: {page},
                  onSelectionChanged: (pages) =>
                      setState(() => _page = pages.single),
                ),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(page),
                  padding: const EdgeInsets.fromLTRB(
                    Gaps.m,
                    Gaps.m,
                    Gaps.m,
                    Gaps.l,
                  ),
                  child: switch (page) {
                    _Page.arrange => _Arrange(_studio, element),
                    _Page.photo => _Photo(_studio, element),
                    _Page.effects => _Effects(_studio, element),
                    _Page.pattern => _Pattern(_studio, element),
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

void _setEffects(
  StudioController studio,
  DesignElement element,
  Effects effects,
) =>
    studio.model.update(studio.pictures.withEffects(element, effects));

class _Arrange extends StatelessWidget {
  const _Arrange(this.studio, this.element);

  final StudioController studio;
  final DesignElement element;

  static const _alignments = {
    AlignTo.left: ('Align left', Icons.align_horizontal_left),
    AlignTo.center: ('Align center', Icons.align_horizontal_center),
    AlignTo.right: ('Align right', Icons.align_horizontal_right),
    AlignTo.top: ('Align top', Icons.align_vertical_top),
    AlignTo.middle: ('Align middle', Icons.align_vertical_center),
    AlignTo.bottom: ('Align bottom', Icons.align_vertical_bottom),
  };

  @override
  Widget build(BuildContext context) {
    final model = studio.model;
    final selection = model.selection;
    final isGroup = selection.length > 1;
    final effects = element.effects;
    void change(DesignElement Function(DesignElement element) by) =>
        model.updateAll([for (final element in selection) by(element)]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isGroup ? 'Line up with each other' : 'Place on this side',
          style: AppTextStyles.small,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final MapEntry(:key, value: (label, icon))
                in _alignments.entries)
              IconButton(
                tooltip: label,
                icon: Icon(icon),
                onPressed:
                    element.locked ? null : () => studio.alignSelection(key),
              ),
          ],
        ),
        LabeledSlider(
          label: 'Opacity',
          value: element.opacity,
          min: 0.05,
          studio: studio,
          onChanged: (value) =>
              change((element) => element.copyWith(opacity: value)),
        ),
        const SizedBox(height: Gaps.s),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              avatar: const Icon(Icons.swap_horiz),
              showCheckmark: false,
              label: const Text('Flip left to right'),
              selected: effects.flipX,
              onSelected: (value) => change(
                (element) => element.copyWith(
                  effects: element.effects.copyWith(flipX: value),
                ),
              ),
            ),
            FilterChip(
              avatar: const Icon(Icons.swap_vert),
              showCheckmark: false,
              label: const Text('Flip upside down'),
              selected: effects.flipY,
              onSelected: (value) => change(
                (element) => element.copyWith(
                  effects: element.effects.copyWith(flipY: value),
                ),
              ),
            ),
            if (!isGroup) ...[
              ActionChip(
                avatar: const Icon(Icons.flip_to_front),
                label: const Text('Forward'),
                onPressed: model.canMove(element, 1)
                    ? () => model.moveLayer(element, 1)
                    : null,
              ),
              ActionChip(
                avatar: const Icon(Icons.flip_to_back),
                label: const Text('Backward'),
                onPressed: model.canMove(element, -1)
                    ? () => model.moveLayer(element, -1)
                    : null,
              ),
            ],
          ],
        ),
        if (studio.product.isCloth) ...[
          const SizedBox(height: Gaps.m),
          const Text('Print', style: AppTextStyles.small),
          const SizedBox(height: 6),
          SegmentedButton<PrintLook>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: PrintLook.fabric,
                icon: Icon(Icons.texture),
                label: Text('In fabric'),
              ),
              ButtonSegment(
                value: PrintLook.flat,
                icon: Icon(Icons.layers_outlined),
                label: Text('Flat print'),
              ),
            ],
            selected: {element.print},
            onSelectionChanged: (looks) =>
                change((element) => element.copyWith(print: looks.single)),
          ),
        ],
      ],
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.studio, this.element);

  final StudioController studio;
  final DesignElement element;

  @override
  Widget build(BuildContext context) {
    final effects = element.effects;
    final content = element.content as ImageContent;
    void set(Effects effects) => _setEffects(studio, element, effects);
    final photo = studio.model.image(content.file)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.crop),
              label: const Text('Crop'),
              onPressed: () => openTool<void>(
                context,
                (_) => CropSheet(
                  photo: photo,
                  crop: effects.crop,
                  onDone: (crop) => set(effects.copyWith(crop: crop)),
                ),
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.auto_fix_normal_outlined),
              label: const Text('Remove background'),
              onPressed: () => openTool<void>(
                context,
                (_) => BackgroundSheet(
                  // Always from the first photo, so nothing is lost twice.
                  photo: studio.model.image(content.original ?? content.file)!,
                  onDone: (bytes) => studio.model.update(
                    element.copyWith(
                      content: studio.model.addImage(
                        bytes,
                        original: content.original ?? content.file,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (content.original case final original?)
              ActionChip(
                avatar: const Icon(Icons.restore),
                label: const Text('Bring the background back'),
                onPressed: () => studio.model.update(
                  element.copyWith(content: ImageContent(original)),
                ),
              ),
          ],
        ),
        const SizedBox(height: Gaps.m),
        const Text('Shape', style: AppTextStyles.small),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mask in MaskShape.values)
              ChoiceChip(
                showCheckmark: false,
                label: Text(mask.label),
                selected: mask == effects.mask,
                onSelected: (_) => set(effects.copyWith(mask: mask)),
              ),
          ],
        ),
        const SizedBox(height: Gaps.m),
        const Text('Filter', style: AppTextStyles.small),
        const SizedBox(height: 6),
        SizedBox(
          height: 92,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final filter in PhotoFilter.values)
                _filter(photo, filter, effects, set),
            ],
          ),
        ),
        const SizedBox(height: Gaps.s),
        for (final (label, value, change) in [
          (
            'Brightness',
            effects.brightness,
            (double v) => effects.copyWith(brightness: v)
          ),
          (
            'Contrast',
            effects.contrast,
            (double v) => effects.copyWith(contrast: v)
          ),
          (
            'Saturation',
            effects.saturation,
            (double v) => effects.copyWith(saturation: v)
          ),
        ])
          LabeledSlider(
            label: label,
            value: value,
            min: -1,
            studio: studio,
            // The middle is easy to find again.
            onChanged: (value) => set(change(value.abs() < 0.04 ? 0 : value)),
          ),
      ],
    );
  }

  Widget _filter(
    Uint8List photo,
    PhotoFilter filter,
    Effects effects,
    ValueChanged<Effects> set,
  ) {
    final colors = photoColors(Effects(filter: filter));
    final picture = Image.memory(
      photo,
      width: 60,
      height: 60,
      cacheWidth: 180,
      fit: BoxFit.cover,
    );
    final isSelected = filter == effects.filter;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Filter ${filter.label}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => set(effects.copyWith(filter: filter)),
        child: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    width: 2,
                    color: isSelected ? AppColors.primary : Colors.transparent,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: colors == null
                      ? picture
                      : ColorFiltered(
                          colorFilter: ColorFilter.matrix(colors),
                          child: picture,
                        ),
                ),
              ),
              const SizedBox(height: 2),
              Text(filter.label, style: AppTextStyles.small),
            ],
          ),
        ),
      ),
    );
  }
}

class _Effects extends StatelessWidget {
  const _Effects(this.studio, this.element);

  final StudioController studio;
  final DesignElement element;

  @override
  Widget build(BuildContext context) {
    final effects = element.effects;
    final (border, shadow, gradient) =
        (effects.border, effects.shadow, effects.gradient);
    void set(Effects effects) => _setEffects(studio, element, effects);
    // To be seen, it must differ from the cloth and from the element.
    final contrast = readableOn(studio.model.design.color);
    final own = switch (element.content) {
      TextContent(:final color) || PictureContent(:final color) => color,
      _ => null,
    };
    // A photo has its own colours, and a code must stay easy to read.
    final canFade =
        element.content is! ImageContent && element.content is! QrContent;

    return Column(
      children: [
        _Switch(
          label: 'Border',
          value: border != null,
          onChanged: (isOn) => set(
            effects.copyWith(
              border: () => isOn
                  ? Outline(
                      color: own == contrast ? AppColors.orange : contrast)
                  : null,
            ),
          ),
        ),
        if (border != null) ...[
          LabeledSlider(
            label: 'Width',
            value: border.width,
            min: 0.005,
            max: Outline.maxWidth,
            text: '${(border.width / Outline.maxWidth * 100).round()}%',
            studio: studio,
            onChanged: (width) => set(
              effects.copyWith(
                border: () => Outline(color: border.color, width: width),
              ),
            ),
          ),
          ColorPickerButton(
            label: 'Border color',
            color: border.color,
            onChanged: (color) => set(
              effects.copyWith(
                border: () => Outline(color: color, width: border.width),
              ),
            ),
          ),
        ],
        _Switch(
          label: 'Shadow',
          value: shadow != null,
          onChanged: (isOn) => set(
            effects.copyWith(
              shadow: () =>
                  isOn ? const DropShadow(color: Color(0xff000000)) : null,
            ),
          ),
        ),
        if (shadow != null) ...[
          LabeledSlider(
            label: 'Distance',
            value: shadow.distance,
            max: DropShadow.maxDistance,
            text:
                '${(shadow.distance / DropShadow.maxDistance * 100).round()}%',
            studio: studio,
            onChanged: (distance) => set(
              effects.copyWith(
                shadow: () => shadow.copyWith(distance: distance),
              ),
            ),
          ),
          LabeledSlider(
            label: 'Softness',
            value: shadow.blur,
            max: DropShadow.maxBlur,
            text: '${(shadow.blur / DropShadow.maxBlur * 100).round()}%',
            studio: studio,
            onChanged: (blur) => set(
              effects.copyWith(shadow: () => shadow.copyWith(blur: blur)),
            ),
          ),
          ColorPickerButton(
            label: 'Shadow color',
            color: shadow.color,
            onChanged: (color) => set(
              effects.copyWith(shadow: () => shadow.copyWith(color: color)),
            ),
          ),
        ],
        if (canFade) ...[
          _Switch(
            label: 'Gradient',
            value: gradient != null,
            onChanged: (isOn) => set(
              effects.copyWith(
                gradient: () => isOn
                    ? const TwoColors(AppColors.orange, AppColors.red)
                    : null,
              ),
            ),
          ),
          if (gradient != null) ...[
            ColorPickerButton(
              label: 'First color',
              color: gradient.from,
              onChanged: (color) => set(
                effects.copyWith(
                  gradient: () =>
                      TwoColors(color, gradient.to, angle: gradient.angle),
                ),
              ),
            ),
            const SizedBox(height: Gaps.s),
            ColorPickerButton(
              label: 'Second color',
              color: gradient.to,
              onChanged: (color) => set(
                effects.copyWith(
                  gradient: () =>
                      TwoColors(gradient.from, color, angle: gradient.angle),
                ),
              ),
            ),
            LabeledSlider(
              label: 'Direction',
              value: gradient.angle,
              max: 345,
              divisions: 23,
              text: '${gradient.angle.round()}°',
              studio: studio,
              onChanged: (angle) => set(
                effects.copyWith(
                  gradient: () =>
                      TwoColors(gradient.from, gradient.to, angle: angle),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _Pattern extends StatelessWidget {
  const _Pattern(this.studio, this.element);

  final StudioController studio;
  final DesignElement element;

  @override
  Widget build(BuildContext context) {
    final effects = element.effects;
    final repeat = effects.repeat;
    void set(Repeat? repeat) => _setEffects(
          studio,
          element,
          effects.copyWith(repeat: () => repeat),
        );
    return Column(
      children: [
        _Switch(
          label: 'Repeat as a pattern',
          value: repeat != null,
          onChanged: (isOn) => set(isOn ? const Repeat() : null),
        ),
        if (repeat != null) ...[
          LabeledSlider(
            label: 'Columns',
            value: repeat.columns.toDouble(),
            min: 1,
            max: Repeat.maxCount.toDouble(),
            divisions: Repeat.maxCount - 1,
            text: '${repeat.columns}',
            studio: studio,
            onChanged: (value) => set(repeat.copyWith(columns: value.round())),
          ),
          LabeledSlider(
            label: 'Rows',
            value: repeat.rows.toDouble(),
            min: 1,
            max: Repeat.maxCount.toDouble(),
            divisions: Repeat.maxCount - 1,
            text: '${repeat.rows}',
            studio: studio,
            onChanged: (value) => set(repeat.copyWith(rows: value.round())),
          ),
          LabeledSlider(
            label: 'Space',
            value: repeat.gap,
            max: 2,
            studio: studio,
            onChanged: (value) => set(repeat.copyWith(gap: value)),
          ),
          _Switch(
            label: 'Shift every second row',
            value: repeat.isShifted,
            onChanged: (value) => set(repeat.copyWith(isShifted: value)),
          ),
        ],
      ],
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label, style: AppTextStyles.label),
        value: value,
        onChanged: onChanged,
      );
}
