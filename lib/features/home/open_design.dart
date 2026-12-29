import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Asks before the design in the studio is replaced, if it was not saved.
Future<bool> mayReplaceDesign(BuildContext context) async {
  final studio = context.read<StudioModel>();
  if (!studio.hasUnsavedWork) return true;
  final discard = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Your last design is not saved'),
      content: const Text('Opening another one throws it away.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Throw away'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Go back to it'),
        ),
      ],
    ),
  );
  if (discard == false && context.mounted) {
    backToHome(context);
    openPage(context, const StudioScreen());
  }
  return discard ?? false;
}

/// Opens a saved [design] in the studio, on top of Home. With [toExport], to
/// make pictures of it.
Future<void> continueDesign(
  BuildContext context,
  SavedDesign design, {
  bool toExport = false,
}) async {
  final studio = context.read<StudioModel>();
  final saved = context.read<SavedDesignsModel>();
  // Coming back to the design that is still open keeps its history, and changes
  // that could not be stored.
  final isOpen = studio.openId == design.id;
  if (!isOpen) {
    if (design.product == null) {
      showMessage(
          context, 'This app does not have the product of this design.');
      return;
    }
    if (!await mayReplaceDesign(context)) return;
    try {
      studio.open(design.project!, await saved.photosOf(design));
    } catch (error) {
      debugPrint('Could not open the design: $error');
      if (context.mounted) {
        showMessage(context, 'This design could not be opened.');
      }
      return;
    }
  }
  if (!context.mounted) return;
  backToHome(context);
  openPage(context, StudioScreen(startsWithExport: toExport));
}

/// How long ago [time] was, in words.
String timeAgo(DateTime time) {
  final passed = DateTime.now().difference(time);
  String some(int count, String unit) =>
      '$count $unit${count == 1 ? '' : 's'} ago';
  if (passed.inMinutes < 1) return 'just now';
  if (passed.inHours < 1) return some(passed.inMinutes, 'minute');
  if (passed.inDays < 1) return some(passed.inHours, 'hour');
  if (passed.inDays < 30) return some(passed.inDays, 'day');
  if (passed.inDays < 365) return some(passed.inDays ~/ 30, 'month');
  return some(passed.inDays ~/ 365, 'year');
}
