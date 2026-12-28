import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/material.dart';

/// Opens a tool that covers most of the page.
Future<T?> openTool<T>(BuildContext context, WidgetBuilder builder) =>
    _open(context, builder, 0.88);

/// Opens a low tool that changes the product above it. The product moves up,
/// so that all of it can be seen.
Future<void> openLowTool(
  BuildContext context,
  StudioController studio,
  WidgetBuilder builder,
) async {
  const height = 0.46;
  final page = Navigator.of(context).overlay!.context.size!;
  studio.sheetTop.value = page.height * (1 - height);
  await _open<void>(context, builder, height);
  if (context.mounted) studio.sheetTop.value = null;
}

Future<T?> _open<T>(
  BuildContext context,
  WidgetBuilder builder,
  double height,
) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.page,
      barrierColor: height < 0.5 ? Colors.transparent : null,
      builder: (context) =>
          FractionallySizedBox(heightFactor: height, child: builder(context)),
    );

/// A slider with its name and its value.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.text,
    this.studio,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;

  /// The value in words. Percent if left out.
  final String? text;
  final ValueChanged<double> onChanged;

  /// Paints faster while the slider is moving.
  final StudioController? studio;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 92, child: Text(label, style: AppTextStyles.small)),
        Expanded(
          child: Slider(
            label: label,
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            semanticFormatterCallback: (_) => '$label ${text ?? ''}',
            onChanged: onChanged,
            onChangeStart: (_) => studio?.isMoving = true,
            onChangeEnd: (_) => studio?.isMoving = false,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            text ?? '${(value * 100).round()}%',
            textAlign: TextAlign.end,
            style: AppTextStyles.small,
          ),
        ),
      ],
    );
  }
}
