import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/features/home/open_design.dart';
import 'package:custom_craft/models/design_sync.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Where the designs are, and whether the account has all of them.
class SyncStatus extends StatelessWidget {
  const SyncStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<DesignSync>();
    final (icon, text) = switch (sync.state) {
      SyncState.off => (
          Icons.smartphone_rounded,
          'Your designs are kept on this device.',
        ),
      SyncState.waiting || SyncState.running => (
          Icons.sync_rounded,
          'Syncing your designs…',
        ),
      SyncState.done => (
          Icons.cloud_done_outlined,
          'Your designs are in your account. '
              'Synced ${timeAgo(sync.doneAt!)}.',
        ),
      SyncState.offline => (
          Icons.cloud_off_rounded,
          'No connection. Your designs are safe on this device and are sent '
              'later.',
        ),
      SyncState.failed => (
          Icons.sync_problem_rounded,
          'Some designs could not be synced. They are safe on this device.',
        ),
      SyncState.loggedOut => (
          Icons.lock_clock_outlined,
          'Your login has expired. Log in again to sync your designs.',
        ),
    };
    final (label, action) = switch (sync.state) {
      SyncState.done => ('Sync now', sync.run),
      SyncState.offline || SyncState.failed => ('Try again', sync.run),
      SyncState.loggedOut => (
          'Log in',
          () => openPage<void>(context, const LoginScreen()),
        ),
      _ => (null, null),
    };
    final skipped = sync.skipped;
    return Row(
      children: [
        Icon(icon, size: 22, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            skipped == 0
                ? text
                : '$text $skipped of them need${skipped == 1 ? 's' : ''} a '
                    'newer version of the app.',
            style: AppTextStyles.small,
          ),
        ),
        if (label != null) TextButton(onPressed: action, child: Text(label)),
      ],
    );
  }
}
