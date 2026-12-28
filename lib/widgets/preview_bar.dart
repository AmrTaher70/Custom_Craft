import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Marks a build that is shared for review, and collects what the team thinks.
class PreviewBar extends StatelessWidget {
  const PreviewBar({super.key, required this.child});

  static const _height = 34.0;

  final Widget child;

  static Future<void> _sendFeedback(Size size, double pixelRatio) async {
    final details = [
      'What did you do, and what happened?',
      '',
      '',
      '',
      '(You can attach a screenshot.)',
      '---',
      'Custom Craft ${AppConfig.version}, '
          '${kIsWeb ? 'browser on ' : ''}${defaultTargetPlatform.name}, '
          '${size.width.round()} x ${size.height.round()} at '
          '${pixelRatio.toStringAsFixed(1)}',
    ].join('\r\n');
    final email = Uri(
      scheme: 'mailto',
      path: AppConfig.supportEmail,
      query: 'subject=${Uri.encodeComponent('Custom Craft preview feedback')}'
          '&body=${Uri.encodeComponent(details)}',
    );
    try {
      await launchUrl(email);
    } catch (error) {
      debugPrint('Could not open an email: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Column(
      children: [
        // Browsers look for something to focus before the first layout, and
        // that fails for a button outside of the pages.
        ExcludeFocus(
          child: Material(
            color: AppColors.ink,
            child: Padding(
              padding: EdgeInsets.only(top: media.padding.top),
              child: SizedBox(
                height: _height,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text(
                        'Preview for the team, not finished',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: Colors.white),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          _sendFeedback(media.size, media.devicePixelRatio),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.yellow,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Feedback'),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery(
            data: media.removePadding(removeTop: true).copyWith(
                  size: Size(
                    media.size.width,
                    media.size.height - _height - media.padding.top,
                  ),
                ),
            child: child,
          ),
        ),
      ],
    );
  }
}
