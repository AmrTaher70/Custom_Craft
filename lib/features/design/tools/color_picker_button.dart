import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_dialog.dart';
import 'package:flutter/material.dart';

/// A button in the current colour that opens the colour picker.
class ColorPickerButton extends StatelessWidget {
  const ColorPickerButton({
    super.key,
    required this.label,
    required this.color,
    required this.onChanged,
    this.onDone,
  });

  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;

  /// Runs when the picker closes.
  final VoidCallback? onDone;

  Future<void> _pick(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          ColorDialog(title: label, color: color, onChanged: onChanged),
    );
    onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.label,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Semantics(
            button: true,
            label: 'Pick $label',
            child: Material(
              color: color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Colors.black26),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _pick(context),
                child: SizedBox(
                  height: 48,
                  child: Icon(
                    Icons.palette_outlined,
                    color: readableOn(color),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A round button in a colour.
class ColorSwatchButton extends StatelessWidget {
  const ColorSwatchButton({
    super.key,
    required this.color,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.onLongPress,
    this.size = 44,
  });

  final Color color;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: size,
          height: size,
          padding: EdgeInsets.all(isSelected ? 4 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: isSelected ? 2 : 1,
              color: isSelected ? AppColors.primary : AppColors.divider,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
        ),
      ),
    );
  }
}
