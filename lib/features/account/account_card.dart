import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

/// The frosted card that holds the login and sign-up forms.
class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.formKey, required this.children});

  final GlobalKey<FormState> formKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0x66FAFAFA),
                  border: Border.all(color: const Color(0xffFCFCFC), width: 4),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A page with a back button, a picture and a short form below it.
class AccountPage extends StatelessWidget {
  const AccountPage({
    super.key,
    required this.formKey,
    required this.title,
    required this.image,
    required this.description,
    required this.children,
  });

  final GlobalKey<FormState> formKey;
  final String title;
  final String image;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: formKey,
              child: Column(
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: SquareBackButton(),
                  ),
                  const SizedBox(height: 8),
                  Text(title, style: AppTextStyles.pageTitle),
                  const SizedBox(height: 24),
                  Image.asset(image, height: 200),
                  const SizedBox(height: 24),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.hint,
                  ),
                  const SizedBox(height: 24),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AccountLink extends StatelessWidget {
  const AccountLink({
    super.key,
    required this.question,
    required this.label,
    required this.onPressed,
  });

  final String question;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.center,
        children: [
          Text(question, style: const TextStyle(fontSize: 16)),
          TextButton(
            onPressed: onPressed,
            child: Text(label, style: const TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }
}
