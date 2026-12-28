import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/validators.dart';
import 'package:custom_craft/features/account/account_card.dart';
import 'package:custom_craft/features/account/reset_password_screen.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/widgets/app_text_field.dart';
import 'package:custom_craft/widgets/email_sent_dialog.dart';
import 'package:custom_craft/widgets/form_submitter.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with FormSubmitter {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    String? token;
    final accepted = await submit(
      () async => token =
          await context.read<AccountService>().requestPasswordReset(email),
      onRefused: (error) => (error.statusCode ?? 0) >= 500
          ? 'The server has a problem. Please try again later.'
          : 'We could not send a reset email to this address.',
    );
    if (!accepted || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => EmailSentDialog(
        title: 'Check your email',
        email: email,
        instructions: 'Follow the instructions in it, then choose a new '
            'password.',
        buttonLabel: 'Reset password',
        onContinue: () {
          Navigator.pop(dialogContext);
          openPage(context, ResetPasswordScreen(email: email, token: token));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AccountPage(
      formKey: formKey,
      title: 'Forgot password',
      image: AssetsData.forgetPassword,
      description: 'Please enter your email address to receive a '
          'verification email',
      children: [
        AppTextField(
          label: 'Email',
          controller: _email,
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          validator: Validators.email,
          autofillHints: const [AutofillHints.email],
          onSubmitted: _send,
        ),
        const SizedBox(height: 24),
        SubmitButton(label: 'Send', isLoading: isLoading, onPressed: _send),
      ],
    );
  }
}
