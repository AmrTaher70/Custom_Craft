import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/ai_tool.dart';
import 'package:custom_craft/features/design/tools/color_tool.dart';
import 'package:custom_craft/features/design/tools/photo_tool.dart';
import 'package:custom_craft/features/design/tools/picture_tool.dart';
import 'package:custom_craft/features/design/tools/text_tool.dart';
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
      backgroundColor: const Color(0xffF5F5F5),
      builder: (_) => FractionallySizedBox(heightFactor: 0.8, child: tool),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 88,
      margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(top: BorderSide(color: Colors.white)),
      ),
      child: Row(
        children: [
          for (final (:label, :icon, :tool) in _tools)
            Expanded(
              child: InkResponse(
                onTap: () => _open(context, tool),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 28),
                    const SizedBox(height: 6),
                    FittedBox(
                      child: Text(label, style: const TextStyle(fontSize: 15)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
