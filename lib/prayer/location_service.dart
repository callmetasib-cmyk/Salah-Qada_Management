import 'package:adhan_dart/adhan_dart.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import 'prayer_schedule.dart';

enum LocationFailureReason {
  servicesDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class GpsLocationResult {
  const GpsLocationResult({
    this.city,
    this.failure,
  });

  final PrayerCity? city;
  final LocationFailureReason? failure;

  bool get isSuccess => city != null;
}

class LocationService {
  const LocationService._();

  static Future<GpsLocationResult> detectCurrentCity({
    bool requestPermission = true,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const GpsLocationResult(
          failure: LocationFailureReason.servicesDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        if (!requestPermission) {
          return const GpsLocationResult(
            failure: LocationFailureReason.permissionDenied,
          );
        }
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const GpsLocationResult(
            failure: LocationFailureReason.permissionDenied,
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const GpsLocationResult(
          failure: LocationFailureReason.permissionDeniedForever,
        );
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }

      if (position == null) {
        return const GpsLocationResult(
          failure: LocationFailureReason.unavailable,
        );
      }

      final nearest = nearestStarterCity(
        position.latitude,
        position.longitude,
      );

      var cityName = '${nearest.name} area';
      var countryCode = nearest.countryCode;

      try {
        final placemarks = await Geocoding().placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          final resolvedName = _pickPlaceName(place);
          if (resolvedName != null && resolvedName.isNotEmpty) {
            cityName = resolvedName;
          }
          final iso = place.isoCountryCode?.trim().toUpperCase();
          if (iso != null && iso.length == 2) {
            countryCode = iso;
          }
        }
      } catch (_) {
        // Offline or platform without geocoder: keep nearest starter city fallback.
      }

      return GpsLocationResult(
        city: PrayerCity(
          name: cityName,
          coordinates: Coordinates(position.latitude, position.longitude),
          timeZone: 'local',
          countryCode: countryCode,
          isGps: true,
        ),
      );
    } catch (_) {
      return const GpsLocationResult(
        failure: LocationFailureReason.unavailable,
      );
    }
  }

  static String? _pickPlaceName(Placemark place) {
    final candidates = [
      place.locality,
      place.subAdministrativeArea,
      place.administrativeArea,
    ];
    for (final candidate in candidates) {
      final trimmed = candidate?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return null;
  }

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
}
