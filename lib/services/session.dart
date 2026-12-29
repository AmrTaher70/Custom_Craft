import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Who is logged in, and whether they have seen the introduction.
class Session extends ChangeNotifier {
  static const _tokenKey = 'token';
  static const _userNameKey = 'userName';
  static const _introSeenKey = 'introSeen';
  static const _isGuestKey = 'isGuest';

  String? _token;
  String? _userName;
  bool _introSeen = false;
  bool _isGuest = false;

  String? get token => _token;
  String? get userName => _userName;
  bool get isLoggedIn => _token != null;
  bool get introSeen => _introSeen;

  /// Whether they chose to go on without an account, so that the app does not
  /// ask every time it opens.
  bool get isGuest => _isGuest;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
    _userName = _token == null ? null : prefs.getString(_userNameKey);
    _introSeen = prefs.getBool(_introSeenKey) ?? false;
    _isGuest = prefs.getBool(_isGuestKey) ?? false;
    notifyListeners();
  }

  /// With [remember] off, the user has to log in again after closing the app.
  Future<void> start({
    required String token,
    required String userName,
    required bool remember,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (remember) {
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userNameKey, userName);
    } else {
      await _forget(prefs);
    }
    await _setGuest(false);
    _token = token;
    _userName = userName;
    notifyListeners();
  }

  Future<void> end() async {
    _token = null;
    _userName = null;
    notifyListeners();
    await _forget(await SharedPreferences.getInstance());
  }

  Future<void> markIntroSeen() async {
    _introSeen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_introSeenKey, true);
  }

  Future<void> continueAsGuest() => _setGuest(true);

  Future<void> _setGuest(bool isGuest) async {
    _isGuest = isGuest;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isGuestKey, isGuest);
  }

  Future<void> _forget(SharedPreferences prefs) async {
    await prefs.remove(_tokenKey);
    await prefs.remove(_userNameKey);
  }
}
