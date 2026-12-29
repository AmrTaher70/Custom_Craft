import 'dart:async';
import 'dart:convert';

import 'package:custom_craft/core/config.dart';
import 'package:http/http.dart' as http;

/// What a tester can report. The server knows the names of these too.
enum FeedbackKind {
  look('look', 'Looks wrong'),
  view3d('3d', '3D view'),
  bug('bug', 'Does not work'),
  slow('slow', 'Slow'),
  idea('idea', 'Idea');

  const FeedbackKind(this.id, this.label);

  final String id;
  final String label;
}

/// Sends what the team thinks of a preview to the server in `ai_server/`.
class FeedbackService {
  FeedbackService({http.Client? client, this.baseUrl = AppConfig.aiUrl})
      : _client = client ?? http.Client();

  /// The server takes nothing longer.
  static const longest = 2000;

  final http.Client _client;
  final String baseUrl;

  /// Whether the server has it now. [about] describes the app and the device.
  Future<bool> send(FeedbackKind kind, String message, String about) async {
    if (baseUrl.isEmpty) return false;
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/feedback'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'kind': kind.id,
              'message': message,
              'about': about,
            }),
          )
          .timeout(const Duration(seconds: 20));
      return response.statusCode == 200;
    } on http.ClientException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  /// An email with the same words, for when the server cannot be reached.
  static Uri email(FeedbackKind kind, String message, String about) => Uri(
        scheme: 'mailto',
        path: AppConfig.supportEmail,
        query: 'subject=${Uri.encodeComponent('Custom Craft: ${kind.label}')}'
            '&body=${Uri.encodeComponent('$message\n\n---\n$about'.replaceAll('\n', '\r\n'))}',
      );
}
