import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:custom_craft/core/config.dart';
import 'package:http/http.dart' as http;

class AiException implements Exception {
  const AiException(this.message);

  /// Written for the user.
  final String message;

  @override
  String toString() => message;
}

/// Draws pictures and cuts out photos on our small server in `ai_server/`,
/// so that no key is in the app.
class AiService {
  AiService({http.Client? client, this.baseUrl = AppConfig.aiUrl})
      : _client = client ?? http.Client();

  /// The server takes nothing larger.
  static const largestPhoto = 10 * 1024 * 1024;

  final http.Client _client;
  final String baseUrl;

  bool get isSetUp => baseUrl.isNotEmpty;

  /// Draws what [prompt] says, in English or Arabic.
  Future<Uint8List> draw(String prompt) => _post(
        '/pictures',
        utf8.encode(jsonEncode({'prompt': prompt})),
        'application/json',
      );

  /// The people or things in [photo], without what is behind them.
  Future<Uint8List> cutOut(Uint8List photo) async {
    if (photo.length > largestPhoto) {
      throw AiException(_messages['photo_too_large']!);
    }
    return _post('/cutouts', photo, 'application/octet-stream');
  }

  Future<Uint8List> _post(String path, Uint8List body, String type) async {
    if (!isSetUp) throw const AiException('AI is not set up yet.');
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: {'Content-Type': type},
            body: body,
          )
          .timeout(const Duration(minutes: 1));
    } on http.ClientException {
      throw const AiException(
        'Could not reach the AI. Check your connection.',
      );
    } on TimeoutException {
      throw const AiException('This took too long. Please try again.');
    }
    if (response.statusCode == 200) return response.bodyBytes;
    throw AiException(
      _messages[_codeOf(response)] ??
          'The AI could not do this now. Please try again later.',
    );
  }

  static String? _codeOf(http.Response response) {
    try {
      return (jsonDecode(response.body) as Map)['code'] as String?;
    } catch (_) {
      return null; // Not from our server.
    }
  }

  static const _messages = {
    'prompt_refused':
        'The AI cannot draw this. Try to describe something else.',
    'prompt_too_long': 'This description is too long. Try a shorter one.',
    'your_limit': 'You have used all your AI tries for today. '
        'There are new ones tomorrow.',
    'our_limit':
        'All AI tries for today are used up. There are new ones tomorrow.',
    'photo_too_large': 'This photo is too large for the AI. '
        'Try one of less than 10 MB.',
    'not_a_photo': 'The AI can only read JPEG, PNG and WebP photos.',
  };
}
