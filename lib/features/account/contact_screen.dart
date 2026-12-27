import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/core/validators.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/app_text_field.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// The email that opens in the user's mail app.
Uri supportEmail({
  required String userName,
  required String subject,
  required String message,
}) {
  final body = '$message\n\nFrom: $userName';
  return Uri(
    scheme: 'mailto',
    path: AppConfig.supportEmail,
    // Not queryParameters: it writes spaces as "+", which mail apps show.
    query: 'subject=${Uri.encodeComponent(subject)}'
        '&body=${Uri.encodeComponent(body)}',
  );
}

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _userName =
      TextEditingController(text: context.read<Session>().userName);
  final _subject = TextEditingController();
  final _message = TextEditingController();

  @override
  void dispose() {
    _userName.dispose();
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    final email = supportEmail(
      userName: _userName.text.trim(),
      subject: _subject.text.trim(),
      message: _message.text.trim(),
    );
    var opened = false;
    try {
      opened = await launchUrl(email);
    } catch (error) {
      debugPrint('Could not open the mail app: $error');
    }
    if (!opened && mounted) {
      showMessage(
        context,
        'No mail app found. Write to ${AppConfig.supportEmail}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                sliver: SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SquareBackButton(),
                  ),
                ),
              ),
              SliverFillRemaining(
                  hasScrollBody: false,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage(AssetsData.contactUsBackground),
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.topCenter,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                          key: _formKey,
                          child: Column(children: [
                            const Icon(Icons.headset_mic_outlined, size: 40),
                            const SizedBox(height: 24),
                            const Text('Contact Us',
                                style: AppTextStyles.pageTitle),
                            const SizedBox(height: 16),
                            const Text(
                              'Feel free to contact us any time. We will get back '
                              'to you as soon as we can.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.hint,
                            ),
                            const SizedBox(height: 24),
                            AppTextField(
                              label: 'User Name',
                              controller: _userName,
                              icon: Icons.person_2_outlined,
                              validator: Validators.required('Username'),
                            ),
                            const SizedBox(height: 16),
                            AppTextField(
                              label: 'Subject',
                              controller: _subject,
                              validator: Validators.required('Subject'),
                            ),
                            const SizedBox(height: 16),
                            AppTextField(
                              label: 'Message',
                              controller: _message,
                              maxLines: 5,
                              validator: Validators.required('Message'),
                            ),
                            const SizedBox(height: 24),
                            SubmitButton(label: 'Send', onPressed: _send),
                          ])),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
