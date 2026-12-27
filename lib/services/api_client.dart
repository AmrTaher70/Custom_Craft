import 'dart:async';
import 'dart:convert';

import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/services/session.dart';
import 'package:http/http.dart' as http;

/// A request the server refused, or that never reached it.
class ApiException implements Exception {
  const ApiException(this.body, {this.statusCode});

  final String body;

  /// Null when there was no answer at all.
  final int? statusCode;

  bool get isOffline => statusCode == null;
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode): $body';
}

/// Sends requests to the Custom Craft backend with the user's login token.
class ApiClient {
  ApiClient(this._session, {http.Client? client})
      : _client = client ?? http.Client();

  static const _timeout = Duration(seconds: 30);

  final Session _session;
  final http.Client _client;

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body);

  Future<dynamic> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final request =
        http.Request(method, Uri.parse('${AppConfig.apiBaseUrl}$path'));
    final token = _session.token;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(_timeout),
      ).timeout(_timeout);
    } on http.ClientException catch (error) {
      throw ApiException(error.message);
    } on TimeoutException {
      throw const ApiException('The server took too long to answer');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.body, statusCode: response.statusCode);
    }
    try {
      return jsonDecode(response.body);
    } on FormatException {
      return response.body; // Some endpoints answer in plain text.
    }
  }
}
