import 'dart:convert';

import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/services/session.dart';
import 'package:flutter/foundation.dart';

/// Everything the app asks the backend to do with a user's account.
///
/// Every method throws an [ApiException] when the server does not accept the
/// request.
class AccountService {
  AccountService(this._api, this._session);

  final ApiClient _api;
  final Session _session;

  Future<void> logIn({
    required String email,
    required String password,
    required bool remember,
  }) async {
    final response = await _api.post('/Account/login', {
      'email': email,
      'password': password,
      'rememberMe': remember,
    });
    if (response
        case {'token': final String token, 'userName': final String userName}) {
      await _session.start(
        token: token,
        userName: userName,
        remember: remember,
      );
    } else {
      throw const ApiException('Unexpected login answer', statusCode: 200);
    }
  }

  Future<void> signUp({
    required String userName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    _checkAccepted(
      await _api.post('/Account/register', {
        'userName': userName,
        'email': email,
        'password': password,
        'confirmPassword': confirmPassword,
      }),
    );
  }

  /// Asks for a password reset email.
  ///
  /// The backend currently also returns the reset token here. It should only
  /// send it by email; once it does, this returns null and the app asks the
  /// user for the code instead.
  Future<String?> requestPasswordReset(String email) async {
    final response = await _api.post('/Account/forgetPassword', {
      'userName': null,
      'email': email,
      'token': null,
    });
    _checkAccepted(response);
    return response is Map ? response['token'] as String? : null;
  }

  Future<void> resetPassword({
    required String email,
    required String token,
    required String newPassword,
    required String confirmPassword,
  }) async {
    _checkAccepted(
      await _api.post('/Account/ResetPassword', {
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
        'token': token,
        'email': email,
      }),
    );
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    _checkAccepted(
      await _api.post('/Account/ChangePassword', {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      }),
    );
  }

  /// Logs out on this device even when the server can't be told about it.
  Future<void> logOut() async {
    try {
      await _api.post('/Account/LogOut', {});
    } on ApiException catch (error) {
      debugPrint('The server did not confirm the log out: $error');
    }
    await _session.end();
  }

  /// Returns null when the user has no profile picture.
  Future<Uint8List?> fetchProfilePicture() async {
    final response = await _api.get('/Account/ProfilePicture');
    if (response is! String || response.isEmpty) return null;
    try {
      return base64Decode(response.trim());
    } on FormatException {
      return null;
    }
  }

  Future<void> uploadProfilePicture(Uint8List picture) async {
    _checkAccepted(
      await _api.post('/Account/ProfilePicture', {
        'profilePictureUrl': base64Encode(picture),
      }),
    );
  }

  /// Some endpoints answer 200 with `success: false`.
  void _checkAccepted(dynamic response) {
    if (response is Map && response['success'] == false) {
      throw ApiException(jsonEncode(response), statusCode: 200);
    }
  }
}
