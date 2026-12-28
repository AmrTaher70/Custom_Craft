import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/validators.dart';
import 'package:custom_craft/features/account/account_card.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/widgets/app_text_field.dart';
import 'package:custom_craft/widgets/form_submitter.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen>
    with FormSubmitter {
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await submit(
      () => context.read<AccountService>().changePassword(
            currentPassword: _currentPassword.text,
            newPassword: _newPassword.text,
            confirmPassword: _confirmPassword.text,
          ),
      onRefused: (error) => error.isUnauthorized
          ? 'Your login has expired. Please log in again.'
          : 'Your password was not changed. Check your current password.',
    );
    if (!saved || !mounted) return;
    showMessage(context, 'Your password was changed.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AccountPage(
      formKey: formKey,
      title: 'Change password',
      image: AssetsData.createNewPassword,
      description: 'Your new password must be different from previously used '
          'passwords',
      children: [
        AppTextField(
          label: 'Current password',
          controller: _currentPassword,
          isPassword: true,
          validator: Validators.required('Current password'),
          autofillHints: const [AutofillHints.password],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'New password',
          controller: _newPassword,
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
          validator: Validators.matches(() => _newPassword.text),
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: _save,
        ),
        const SizedBox(height: 24),
        SubmitButton(label: 'Save', isLoading: isLoading, onPressed: _save),
      ],
    );
  }
}
