import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/widgets/feedback_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Marks a build that is shared for review, and collects what the team thinks.
class PreviewBar extends StatelessWidget {
  const PreviewBar({super.key, required this.child});

  static const _height = 34.0;

  final Widget child;

  /// The bar lies above all pages, so it needs a way to open something there.
  static final navigator = GlobalKey<NavigatorState>();

  static bool _isOpen = false;

  static Future<void> _open(MediaQueryData media) async {
    final page = navigator.currentState;
    if (_isOpen || page == null) return;
    _isOpen = true;
    await showModalBottomSheet<void>(
      context: page.context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.page,
      builder: (_) => FeedbackSheet(
        about: [
          'Custom Craft ${AppConfig.version}',
          if (AppConfig.build.isNotEmpty) AppConfig.build,
          '${kIsWeb ? 'browser on ' : ''}${defaultTargetPlatform.name}',
          '${media.size.width.round()} x ${media.size.height.round()} at '
              '${media.devicePixelRatio.toStringAsFixed(1)}',
        ].join(', '),
      ),
    );
    _isOpen = false;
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
                      onPressed: () => _open(media),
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
          // Pages hide what lies below them from screen readers. Without a node
          // of their own, that would include this bar.
          child: Semantics(
            container: true,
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
        ),
      ],
    );
  }
}
