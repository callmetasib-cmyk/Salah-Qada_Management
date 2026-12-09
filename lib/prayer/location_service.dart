import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone_finder/timezone_finder.dart' as timezone_finder;

import 'prayer_schedule.dart';

const _approximateFixConfirmationThresholdMeters = 1000.0;
const _maxPositionAccuracyMeters = 5000.0;

enum LocationFailureReason {
  servicesDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
  timeZoneUnavailable,
}

class GpsLocationResult {
  const GpsLocationResult({this.city, this.failure, this.accuracyMeters});

  final PrayerCity? city;
  final LocationFailureReason? failure;
  final double? accuracyMeters;

  bool get isSuccess => city != null;

  double? get confirmationAccuracyMeters {
    final accuracy = accuracyMeters;
    return accuracy != null &&
            accuracy > _approximateFixConfirmationThresholdMeters
        ? accuracy
        : null;
  }
}

class LocationService {
  const LocationService._();

  static const _maxPositionAge = Duration(minutes: 10);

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
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } on TimeoutException {
        position = await Geolocator.getLastKnownPosition();
      }

      if (position == null ||
          !isAcceptablePosition(position, now: DateTime.now())) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown == null ||
            !isAcceptablePosition(lastKnown, now: DateTime.now())) {
          return const GpsLocationResult(
            failure: LocationFailureReason.unavailable,
          );
        }
        position = lastKnown;
      }

      final nearest = nearestStarterCity(position.latitude, position.longitude);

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

      final timeZone = kIsWeb
          ? 'local'
          : timeZoneForCoordinates(position.latitude, position.longitude);
      if (timeZone == null) {
        return const GpsLocationResult(
          failure: LocationFailureReason.timeZoneUnavailable,
        );
      }

      return GpsLocationResult(
        city: PrayerCity(
          name: cityName,
          coordinates: Coordinates(position.latitude, position.longitude),
          timeZone: timeZone,
          countryCode: countryCode,
          isGps: true,
        ),
        accuracyMeters: position.accuracy,
      );
    } catch (_) {
      return const GpsLocationResult(
        failure: LocationFailureReason.unavailable,
      );
    }
  }

  @visibleForTesting
  static bool isAcceptablePosition(Position position, {required DateTime now}) {
    final age = now.difference(position.timestamp);
    return position.latitude.isFinite &&
        position.latitude >= -90 &&
        position.latitude <= 90 &&
        position.longitude.isFinite &&
        position.longitude >= -180 &&
        position.longitude <= 180 &&
        position.accuracy.isFinite &&
        position.accuracy >= 0 &&
        position.accuracy <= _maxPositionAccuracyMeters &&
        age >= Duration.zero &&
        age <= _maxPositionAge;
  }

  @visibleForTesting
  static String? timeZoneForCoordinates(double latitude, double longitude) =>
      timezone_finder.findLocation(longitude, latitude)?.name;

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
