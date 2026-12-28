import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/core/assets.dart';
import 'package:flutter/material.dart';

/// Tells the user to look for an email from us.
class EmailSentDialog extends StatelessWidget {
  const EmailSentDialog({
    super.key,
    required this.title,
    required this.email,
    required this.instructions,
    required this.buttonLabel,
    required this.onContinue,
  });

  final String title;
  final String email;
  final String instructions;
  final String buttonLabel;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(fontSize: 16, color: AppColors.icon);
    return AlertDialog(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      actionsAlignment: MainAxisAlignment.center,
      title: Text(title, textAlign: TextAlign.center),
      titleTextStyle: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.icon,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(AssetsData.goConfirmEmail),
            const SizedBox(height: 12),
            const Text('We sent an email to', style: body),
            Text(
              email,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.blue),
            ),
            const SizedBox(height: 8),
            Text(instructions, textAlign: TextAlign.center, style: body),
          ],
        ),
      ),
      actions: [
        ElevatedButton(onPressed: onContinue, child: Text(buttonLabel)),
      ],
    );
  }
}
