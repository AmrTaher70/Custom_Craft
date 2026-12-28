import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/ai_tool.dart';
import 'package:custom_craft/features/design/tools/color_tool.dart';
import 'package:custom_craft/features/design/tools/photo_tool.dart';
import 'package:custom_craft/features/design/tools/picture_tool.dart';
import 'package:custom_craft/features/design/tools/text_tool.dart';
import 'package:custom_craft/widgets/tool_buttons.dart';
import 'package:flutter/material.dart';

/// The buttons that open the design tools.
class DesignToolBar extends StatelessWidget {
  const DesignToolBar({super.key});

  static const _tools = <({String label, IconData icon, Widget tool})>[
    (label: 'AI', icon: Icons.auto_fix_high_outlined, tool: AiTool()),
    (label: 'Text', icon: Icons.text_fields_outlined, tool: TextTool()),
    (label: 'Color', icon: Icons.color_lens_outlined, tool: ColorTool()),
    (label: 'Shapes', icon: Icons.circle_outlined, tool: ShapeTool()),
    (label: 'Icons', icon: Icons.insert_emoticon_outlined, tool: IconTool()),
    (label: 'Photos', icon: Icons.photo_outlined, tool: PhotoTool()),
  ];

  void _open(BuildContext context, Widget tool) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.page,
      builder: (_) => FractionallySizedBox(heightFactor: 0.8, child: tool),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ToolButtons(
      tools: [
        for (final (:label, :icon, :tool) in _tools)
          (label, icon, () => _open(context, tool)),
      ],
    );
  }
}
