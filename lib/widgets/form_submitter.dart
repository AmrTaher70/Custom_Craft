import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:flutter/material.dart';

/// Shared behaviour for pages with a form that is sent to the server.
mixin FormSubmitter<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool isLoading = false;

  /// Checks the form, then runs [send]. Returns true only if the server
  /// accepted it; otherwise the user is told what went wrong.
  Future<bool> submit(
    Future<void> Function() send, {
    required String Function(ApiException error) onRefused,
  }) async {
    if (isLoading || !formKey.currentState!.validate()) return false;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() => isLoading = true);
    try {
      await send();
      return mounted;
    } on ApiException catch (error) {
      debugPrint('$error');
      if (mounted) {
        showMessage(
          context,
          error.isOffline
              ? 'Could not reach the server. Check your connection.'
              : onRefused(error),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }
}
