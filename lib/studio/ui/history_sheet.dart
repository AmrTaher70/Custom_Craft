import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

/// Everything that was done to the design, the last first. A tap goes back to
/// that moment, or forward again.
class HistorySheet extends StatelessWidget {
  const HistorySheet({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(
        title: 'History',
        onDone: () => Navigator.pop(context),
      ),
      body: ListenableBuilder(
        listenable: studio.model,
        builder: (context, _) {
          final history = studio.model.history;
          final steps = history.steps;
          return Material(
            type: MaterialType.transparency,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: Gaps.s),
              itemCount: steps.length,
              itemBuilder: (_, i) {
                final step = steps.length - 1 - i;
                final isCurrent = step == history.current;
                return ListTile(
                  dense: true,
                  selected: isCurrent,
                  selectedTileColor: AppColors.tint,
                  leading: Icon(
                    isCurrent
                        ? Icons.radio_button_checked
                        : step > history.current
                            ? Icons.redo_rounded
                            : Icons.check_rounded,
                    size: 20,
                  ),
                  title: Text(
                    steps[step].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      color: step > history.current
                          ? AppColors.mutedText
                          : AppColors.ink,
                    ),
                  ),
                  trailing: isCurrent
                      ? const Text('Now', style: AppTextStyles.small)
                      : null,
                  onTap: () => studio.goTo(step),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
