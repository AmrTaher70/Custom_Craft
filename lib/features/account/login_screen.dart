import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/core/validators.dart';
import 'package:custom_craft/features/account/account_card.dart';
import 'package:custom_craft/features/account/forgot_password_screen.dart';
import 'package:custom_craft/features/account/sign_up_screen.dart';
import 'package:custom_craft/features/home/home_screen.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/widgets/app_text_field.dart';
import 'package:custom_craft/widgets/form_submitter.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with FormSubmitter {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    final loggedIn = await submit(
      () => context.read<AccountService>().logIn(
            email: _email.text.trim(),
            password: _password.text,
            remember: _remember,
          ),
      onRefused: (error) => (error.statusCode ?? 0) >= 500
          ? 'The server has a problem. Please try again later.'
          : 'Wrong email address or password. Please try again.',
    );
    if (loggedIn && mounted) restartAt(context, const HomeScreen());
  }

  @override
  Widget build(BuildContext context) {
    return AccountCard(
      formKey: formKey,
      children: [
        Center(child: Image.asset(AssetsData.logo, height: 59, width: 70)),
        const SizedBox(height: 16),
        const Text('Welcome back', style: AppTextStyles.pageTitle),
        const SizedBox(height: 24),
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
          validator: Validators.required('Password'),
          autofillHints: const [AutofillHints.password],
          onSubmitted: _logIn,
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          // Two lines when the text is large.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MergeSemantics(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _remember = !_remember),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _remember,
                        onChanged: (value) =>
                            setState(() => _remember = value!),
                      ),
                      const Flexible(child: Text('Remember me')),
                      const SizedBox(width: Gaps.s),
                    ],
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed: () =>
                    openPage(context, const ForgotPasswordScreen()),
                child: const Text('Forgot password?'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SubmitButton(label: 'Log in', isLoading: isLoading, onPressed: _logIn),
        const SizedBox(height: 16),
        AccountLink(
          question: 'Don’t have an account?',
          label: 'Sign up',
          onPressed: () => openPage(context, const SignUpScreen()),
        ),
        Center(
          child: TextButton(
            onPressed: () {
              context.read<Session>().continueAsGuest();
              restartAt(context, const HomeScreen());
            },
            child: const Text('Continue without an account'),
          ),
        ),
      ],
    );
  }
}
