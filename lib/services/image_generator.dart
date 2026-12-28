import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:custom_craft/core/config.dart';
import 'package:http/http.dart' as http;

class ImageGeneratorException implements Exception {
  const ImageGeneratorException(this.message);

  /// Written for the user.
  final String message;

  @override
  String toString() => message;
}

/// Turns a text prompt into a picture with Stability AI.
class ImageGenerator {
  ImageGenerator({http.Client? client, this.apiKey = AppConfig.stabilityApiKey})
      : _client = client ?? http.Client();

  static final _url = Uri.parse(
    'https://api.stability.ai/v1/generation/stable-diffusion-xl-1024-v1-0/text-to-image',
  );

  final http.Client _client;
  final String apiKey;

  bool get isSetUp => apiKey.isNotEmpty;

  Future<Uint8List> generate(String prompt) async {
    if (!isSetUp) {
      throw const ImageGeneratorException('AI images are not set up yet.');
    }

    final http.Response response;
    try {
      response = await _client
          .post(
            _url,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'image/png',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'text_prompts': [
                {'text': prompt, 'weight': 1},
              ],
              'cfg_scale': 7,
              'height': 1024,
              'width': 1024,
              'samples': 1,
              'steps': 30,
            }),
          )
          .timeout(const Duration(minutes: 1));
    } on http.ClientException {
      throw const ImageGeneratorException(
        'Could not reach the image generator. Check your connection.',
      );
    } on TimeoutException {
      throw const ImageGeneratorException(
        'The image took too long. Please try again.',
      );
    }

    if (response.statusCode != 200) {
      throw const ImageGeneratorException(
        'The image could not be created. Try to describe it differently.',
      );
    }
    return response.bodyBytes;
  }
}
