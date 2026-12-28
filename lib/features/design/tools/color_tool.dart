import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/studio/model/json_values.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _basicColors = [
  Color(0xffE7C4C8),
  Color(0xff95A6DB),
  Color(0xffCBD3D2),
  Color(0xff004F4C),
  Color(0xff8D8F8C),
  Color(0xff1F201F),
  Color(0xffB87193),
  Color(0xff98C6C1),
  Color(0xff698360),
  Color(0xffB7A798),
  Color(0xffE44453),
  Colors.green,
  Colors.blue,
  Colors.purple,
  Colors.pink,
  Colors.brown,
  Colors.cyan,
  Colors.indigo,
];

/// Picks the colour of the product.
class ColorTool extends StatefulWidget {
  const ColorTool({super.key});

  @override
  State<ColorTool> createState() => _ColorToolState();
}

class _ColorToolState extends State<ColorTool> {
  late Color? _color = context.read<DesignModel>().productColor;

  void _done() {
    final color = _color;
    if (color != null) context.read<DesignModel>().setProductColor(color);
    Navigator.pop(context);
  }

  void _pick(Color color) => setState(() => _color = color);

  Widget _swatches(List<Color> colors) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final color in colors)
            ColorSwatchButton(
              color: color,
              label: 'Product color ${colorToHex(color)}',
              isSelected: color == _color,
              onTap: () => _pick(color),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final usedColors = context.watch<DesignModel>().usedColors;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Color', onDone: _done),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          const Text('Colors', style: AppTextStyles.label),
          const SizedBox(height: Gaps.s),
          _swatches(_basicColors),
          const SizedBox(height: Gaps.m),
          ColorPickerButton(
            label: 'Any color',
            color: _color ?? Colors.white,
            onChanged: _pick,
          ),
          if (usedColors.isNotEmpty) ...[
            const SizedBox(height: Gaps.l),
            const Text('Used before', style: AppTextStyles.label),
            const SizedBox(height: Gaps.s),
            _swatches(usedColors),
          ],
          const SizedBox(height: Gaps.l),
        ],
      ),
    );
  }
}
