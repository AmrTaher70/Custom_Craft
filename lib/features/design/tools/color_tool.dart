import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/design_model.dart';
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

  Widget _swatches(List<Color> colors) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final color in colors)
            GestureDetector(
              onTap: () => setState(() => _color = color),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    width: 3,
                    color: color == _color
                        ? AppColors.primary
                        : Colors.transparent,
                  ),
                ),
                child: color == _color
                    ? const Icon(Icons.check, color: Colors.white, size: 20)
                    : null,
              ),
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
          const Text('Pick Color', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 16),
          _swatches(_basicColors),
          const Divider(height: 48),
          if (usedColors.isNotEmpty) ...[
            const Text('Used Colors', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 16),
            _swatches(usedColors),
          ],
        ],
      ),
    );
  }
}
