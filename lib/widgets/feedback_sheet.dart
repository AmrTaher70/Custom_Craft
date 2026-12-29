import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/services/feedback_service.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where testers write what they noticed.
class FeedbackSheet extends StatefulWidget {
  const FeedbackSheet({super.key, required this.about});

  /// The app and the device, sent along with the message.
  final String about;

  @override
  State<FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<FeedbackSheet> {
  /// What was written and not sent, in case the sheet closes by accident.
  static String _draft = '';

  late final TextEditingController _message =
      TextEditingController(text: _draft)
        ..addListener(() => setState(() => _draft = _message.text));
  FeedbackKind _kind = FeedbackKind.bug;
  bool _isSending = false;
  bool _hasFailed = false;

  String get _text => _message.text.trim();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _isSending = true);
    final isSent =
        await context.read<FeedbackService>().send(_kind, _text, widget.about);
    if (isSent) _draft = '';
    if (!mounted) return;
    if (!isSent) {
      setState(() {
        _isSending = false;
        _hasFailed = true;
      });
      return;
    }
    Navigator.pop(context);
    showMessage(context, 'Thank you. Your feedback was sent.');
  }

  Future<void> _sendEmail() async {
    var isOpen = false;
    try {
      isOpen = await launchUrl(
        FeedbackService.email(_kind, _text, widget.about),
      );
    } catch (error) {
      debugPrint('Could not open an email: $error');
    }
    if (!isOpen && mounted) {
      showMessage(context, 'There is no email app on this device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _text.isNotEmpty && !_isSending;
    return Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ToolAppBar(title: 'Feedback'),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, Gaps.s, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: Gaps.s,
                    runSpacing: Gaps.s,
                    children: [
                      for (final kind in FeedbackKind.values)
                        ChoiceChip(
                          label: Text(kind.label),
                          selected: kind == _kind,
                          onSelected: (_) => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gaps.m),
                  TextField(
                    controller: _message,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: FeedbackService.longest,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'What did you do, and what happened?',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: Gaps.s),
                  Text(
                    'Sent with it: ${widget.about}, and the name of your '
                    'browser.',
                    style: AppTextStyles.small,
                  ),
                  if (_hasFailed) ...[
                    const SizedBox(height: Gaps.m),
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        'This could not be sent. Try again, or send it as an '
                        'email.',
                      ),
                    ),
                  ],
                  const SizedBox(height: Gaps.m),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: canSend ? _send : null,
                      child: Text(_isSending ? 'Sending…' : 'Send'),
                    ),
                  ),
                  if (_hasFailed)
                    TextButton(
                      onPressed: canSend ? _sendEmail : null,
                      child: const Text('Send as an email'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
