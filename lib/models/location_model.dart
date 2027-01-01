import 'dart:convert';

import 'package:custom_craft/models/places.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the user wants things delivered or printed.
@immutable
class UserPlace {
  const UserPlace({
    required this.countryCode,
    required this.countryName,
    required this.currency,
    required this.city,
    this.latitude,
    this.longitude,
  });

  UserPlace.at(Country country, City city)
      : this(
          countryCode: country.code,
          countryName: country.name,
          currency: country.currency,
          city: city.name,
          latitude: city.latitude,
          longitude: city.longitude,
        );

  factory UserPlace.fromJson(Map<String, dynamic> json) => UserPlace(
        countryCode: json['country'] as String,
        countryName: json['countryName'] as String,
        currency: json['currency'] as String,
        city: json['city'] as String,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
      );

  final String countryCode;
  final String countryName;
  final String currency;
  final String city;

  /// Of the city, not of the user. Null for a city that the app does not know.
  final double? latitude;
  final double? longitude;

  String get label => '$city, $countryName';

  Map<String, dynamic> toJson() => {
        'country': countryCode,
        'countryName': countryName,
        'currency': currency,
        'city': city,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      };
}

/// Remembers the place on the device, for guests and for each account.
class LocationModel extends ChangeNotifier {
  static const _guest = 'guest';

  String? _owner;
  UserPlace? _place;

  /// Null until somebody has chosen one.
  UserPlace? get place => _place;

  (double, double)? _position;

  /// Where the device was when it found [place], to measure distances from. It
  /// is forgotten when the app is closed. Null for a place from the list.
  (double, double)? get position => _position;

  static String _key(String owner) => 'place.$owner';

  /// Somebody who logs in for the first time keeps the place they chose as a
  /// guest.
  Future<void> showPlaceOf(String? userName) async {
    final owner = userName == null ? _guest : 'user:$userName';
    if (owner == _owner) return;
    _owner = owner;
    final prefs = await SharedPreferences.getInstance();
    if (owner != _owner) return;
    final place = _read(prefs, owner) ?? _read(prefs, _guest);
    if (place?.label != _place?.label) _position = null;
    _place = place;
    notifyListeners();
  }

  static UserPlace? _read(SharedPreferences prefs, String owner) {
    final text = prefs.getString(_key(owner));
    if (text == null) return null;
    try {
      return UserPlace.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (error) {
      debugPrint('Could not read the place: $error');
      return null;
    }
  }

  Future<void> choose(UserPlace place, {(double, double)? position}) async {
    _place = place;
    _position = position;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(_owner ?? _guest), jsonEncode(place.toJson()));
  }
}
