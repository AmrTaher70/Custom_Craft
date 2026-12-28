import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/core/validators.dart';
import 'package:custom_craft/features/account/account_card.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/widgets/app_text_field.dart';
import 'package:custom_craft/widgets/email_sent_dialog.dart';
import 'package:custom_craft/widgets/form_submitter.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Always opened above the login page, so leaving it returns there.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> with FormSubmitter {
  final _userName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  @override
  void dispose() {
    _userName.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  String _refusal(ApiException error) {
    if (error.body.contains('This UserName is already taken')) {
      return 'This user name is already taken. Please try another one.';
    }
    if (error.body.contains('This email is already in use')) {
      return 'This email is already in use. Please try another one.';
    }
    return 'The account could not be created. Please try again later.';
  }

  Future<void> _signUp() async {
    final email = _email.text.trim();
    final signedUp = await submit(
      () => context.read<AccountService>().signUp(
            userName: _userName.text.trim(),
            email: email,
            password: _password.text,
            confirmPassword: _confirmPassword.text,
          ),
      onRefused: _refusal,
    );
    if (!signedUp || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => EmailSentDialog(
        title: 'Confirm your email address',
        email: email,
        instructions: 'Open the confirmation link in it, then log in.',
        buttonLabel: 'Log in',
        onContinue: () => Navigator.pop(dialogContext),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AccountCard(
      formKey: formKey,
      children: [
        Center(child: Image.asset(AssetsData.logo, height: 59, width: 70)),
        const SizedBox(height: 16),
        const Text('Create your account', style: AppTextStyles.pageTitle),
        const SizedBox(height: 24),
        AppTextField(
          label: 'User name',
          controller: _userName,
          icon: Icons.person_2_outlined,
          validator: Validators.required('User name'),
          autofillHints: const [AutofillHints.newUsername],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Email',
          controller: _email,
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          validator: Validators.email,
          autofillHints: const [AutofillHints.email],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Password',
          controller: _password,
          isPassword: true,
          validator: Validators.newPassword,
          help: Validators.passwordRule,
          autofillHints: const [AutofillHints.newPassword],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Confirm password',
          controller: _confirmPassword,
          isPassword: true,
          validator: Validators.matches(() => _password.text),
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: _signUp,
        ),
        const SizedBox(height: 24),
        SubmitButton(
          label: 'Sign up',
          isLoading: isLoading,
          onPressed: _signUp,
        ),
        const SizedBox(height: 16),
        AccountLink(
          question: 'Already have an account?',
          label: 'Log in',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
