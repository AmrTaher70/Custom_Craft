import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/validators.dart';
import 'package:custom_craft/features/account/account_card.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/widgets/app_text_field.dart';
import 'package:custom_craft/widgets/form_submitter.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Sets a new password for someone who forgot theirs.
///
/// Asks for the code from the email when the server did not return [token].
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.email, this.token});

  final String email;
  final String? token;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen>
    with FormSubmitter {
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await submit(
      () => context.read<AccountService>().resetPassword(
            email: widget.email,
            token: widget.token ?? _code.text.trim(),
            newPassword: _password.text,
            confirmPassword: _confirmPassword.text,
          ),
      onRefused: (_) => 'Your password was not changed. Please request a new '
          'reset email and try again.',
    );
    if (!saved || !mounted) return;
    showMessage(context, 'Your password was changed. Please log in.');
    restartAt(context, const LoginScreen());
  }

  @override
  Widget build(BuildContext context) {
    return AccountPage(
      formKey: formKey,
      title: 'Create a new password',
      image: AssetsData.newPassword,
      description: 'Your new password must be different from previously used '
          'passwords',
      children: [
        if (widget.token == null) ...[
          AppTextField(
            label: 'Code from the email',
            controller: _code,
            icon: Icons.pin_outlined,
            validator: Validators.required('Code'),
          ),
          const SizedBox(height: 16),
        ],
        AppTextField(
          label: 'New password',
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
          onSubmitted: _save,
        ),
        const SizedBox(height: 24),
        SubmitButton(label: 'Save', isLoading: isLoading, onPressed: _save),
      ],
    );
  }
}
