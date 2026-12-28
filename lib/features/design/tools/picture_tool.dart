import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/tinted_picture.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ShapeTool extends StatelessWidget {
  const ShapeTool({super.key});

  @override
  Widget build(BuildContext context) {
    final design = context.watch<DesignModel>();
    return PictureTool(
      title: 'Shapes',
      colorLabel: 'Shape color',
      pictures: AssetsData.shapes,
      selected: design.shape,
      color: design.shapeColor,
      onSelected: design.setShape,
      onColorChanged: design.setShapeColor,
    );
  }
}

class IconTool extends StatelessWidget {
  const IconTool({super.key});

  @override
  Widget build(BuildContext context) {
    final design = context.watch<DesignModel>();
    return PictureTool(
      title: 'Icons',
      colorLabel: 'Icon color',
      pictures: AssetsData.icons,
      selected: design.icon,
      color: design.iconColor,
      onSelected: design.setIcon,
      onColorChanged: design.setIconColor,
    );
  }
}

/// Picks one picture and its colour. Tapping the selected picture removes it.
class PictureTool extends StatelessWidget {
  const PictureTool({
    super.key,
    required this.title,
    required this.colorLabel,
    required this.pictures,
    required this.selected,
    required this.color,
    required this.onSelected,
    required this.onColorChanged,
    this.onDone,
  });

  final String title;
  final String colorLabel;
  final List<String> pictures;
  final String? selected;
  final Color color;
  final ValueChanged<String?> onSelected;
  final ValueChanged<Color> onColorChanged;

  /// Runs when "Done" is tapped, before the tool closes.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final selected = this.selected;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(
        title: title,
        onDone: () {
          onDone?.call();
          Navigator.pop(context);
        },
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            Container(
              height: 180,
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              alignment: Alignment.center,
              child: selected == null
                  ? const Text(
                      'Tap one to add it, and again to remove it',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.hint,
                    )
                  : TintedPicture.flat(
                      selected,
                      color: color,
                    ),
            ),
            const SizedBox(height: 16),
            ColorPickerButton(
              label: colorLabel,
              color: color,
              onChanged: onColorChanged,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GridView.builder(
                itemCount: pictures.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                ),
                itemBuilder: (_, index) {
                  final picture = pictures[index];
                  final isSelected = picture == selected;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(isSelected ? null : picture),
                    child: Container(
                      margin: const EdgeInsets.all(8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          width: 2,
                          color: isSelected
                              ? AppColors.primary
                              : Colors.transparent,
                        ),
                      ),
                      child: Image.asset(picture),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
