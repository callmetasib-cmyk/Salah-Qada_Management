import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:salah_qada_tracker/prayer/location_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  group('LocationService position validation', () {
    final now = DateTime.utc(2026, 12, 4, 12);

    Position position({
      double latitude = 23.8103,
      double longitude = 90.4125,
      double accuracy = 25,
      Duration age = const Duration(minutes: 1),
    }) {
      return Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: now.subtract(age),
        accuracy: accuracy,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
    }

    test('accepts a recent accurate coordinate within valid bounds', () {
      expect(
        LocationService.isAcceptablePosition(position(), now: now),
        isTrue,
      );
    });

    test('accepts a recent approximate fix within city-level bounds', () {
      expect(
        LocationService.isAcceptablePosition(
          position(accuracy: 3000),
          now: now,
        ),
        isTrue,
      );
    });

    test('rejects stale or unusably inaccurate coordinates', () {
      expect(
        LocationService.isAcceptablePosition(
          position(age: const Duration(minutes: 11)),
          now: now,
        ),
        isFalse,
      );
      expect(
        LocationService.isAcceptablePosition(
          position(accuracy: 5001),
          now: now,
        ),
        isFalse,
      );
    });

    test('marks fixes over 1 km for user confirmation', () {
      expect(
        GpsLocationResult(accuracyMeters: 1000).confirmationAccuracyMeters,
        isNull,
      );
      expect(
        GpsLocationResult(accuracyMeters: 1001).confirmationAccuracyMeters,
        1001,
      );
    });

    test('rejects coordinates outside valid latitude and longitude ranges', () {
      expect(
        LocationService.isAcceptablePosition(position(latitude: 91), now: now),
        isFalse,
      );
      expect(
        LocationService.isAcceptablePosition(
          position(longitude: 181),
          now: now,
        ),
        isFalse,
      );
    });

    test('resolves GPS coordinates to IANA time zones offline', () {
      expect(
        LocationService.timeZoneForCoordinates(23.8103, 90.4125),
        'Asia/Dhaka',
      );
      expect(
        LocationService.timeZoneForCoordinates(40.7128, -74.0060),
        'America/New_York',
      );
    });
  });
}
