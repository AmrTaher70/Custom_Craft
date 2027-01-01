import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

class City {
  const City(this.name, this.latitude, this.longitude);

  final String name;
  final double latitude;
  final double longitude;
}

class Country {
  const Country({
    required this.code,
    required this.name,
    required this.currency,
    required this.cities,
  });

  /// Two letters, such as EG.
  final String code;
  final String name;

  /// Three letters, such as EGP.
  final String currency;

  /// The largest come first.
  final List<City> cities;
}

/// All countries with their larger cities, see tool/places/places.mjs.
class Places {
  const Places(this.countries);

  factory Places.fromJson(Map<String, dynamic> json) => Places([
        for (final MapEntry(key: code, value: country) in json.entries)
          Country(
            code: code,
            name: (country as Map)['name'] as String,
            currency: country['currency'] as String,
            cities: [
              for (final city in country['cities'] as List) _city('$city'),
            ],
          ),
      ]);

  static City _city(String line) {
    final [name, latitude, longitude] = line.split('|');
    return City(name, double.parse(latitude), double.parse(longitude));
  }

  static Places? _loaded;

  static Future<Places> load() async => _loaded ??= Places.fromJson(
        jsonDecode(
          await rootBundle.loadString('assets/places/places.json',
              cache: false),
        ) as Map<String, dynamic>,
      );

  /// In the order of the alphabet.
  final List<Country> countries;

  Country? country(String? code) {
    for (final country in countries) {
      if (country.code == code) return country;
    }
    return null;
  }

  /// The city closest to a place. It is found here, so the place itself never
  /// leaves the device.
  (Country, City)? nearest(double latitude, double longitude) {
    (Country, City)? best;
    var least = double.infinity;
    for (final country in countries) {
      for (final city in country.cities) {
        final distance = kilometresBetween(
          latitude,
          longitude,
          city.latitude,
          city.longitude,
        );
        if (distance < least) (best, least) = ((country, city), distance);
      }
    }
    return best;
  }
}

/// Along the surface of the earth.
double kilometresBetween(
  double latitudeA,
  double longitudeA,
  double latitudeB,
  double longitudeB,
) {
  double radians(double degrees) => degrees * math.pi / 180;
  double square(double x) => x * x;
  final h = square(math.sin(radians(latitudeB - latitudeA) / 2)) +
      math.cos(radians(latitudeA)) *
          math.cos(radians(latitudeB)) *
          square(math.sin(radians(longitudeB - longitudeA) / 2));
  return 2 * 6371 * math.asin(math.sqrt(math.min(1, h)));
}
