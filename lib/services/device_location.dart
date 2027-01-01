import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Why there is no place, in words for the user.
class LocationException implements Exception {
  const LocationException(this.message);

  final String message;
}

/// Asks the device where it is. Only call it after the user asked for that.
class DeviceLocation {
  const DeviceLocation();

  /// The rough place as latitude and longitude.
  Future<(double, double)> find() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LocationException(
          'Your location was not shared. Choose your city from the list, or '
          'allow it in the settings.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return (position.latitude, position.longitude);
    } on LocationException {
      rethrow;
    } on LocationServiceDisabledException {
      throw const LocationException(
        'Location is turned off on this device. Choose your city from the '
        'list.',
      );
    } catch (error) {
      debugPrint('Could not find the location: $error');
      throw const LocationException(
        'Your location could not be found. Choose your city from the list.',
      );
    }
  }
}
