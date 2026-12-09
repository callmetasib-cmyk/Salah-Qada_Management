import 'package:flutter_test/flutter_test.dart';
import 'package:salah_qada_tracker/prayer/prayer_schedule.dart';
import 'package:salah_qada_tracker/prayer/prayer_tier.dart';
import 'package:salah_qada_tracker/reminders/reminder_planner.dart';
import 'package:salah_qada_tracker/reminders/reminder_strings.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  final dhaka = starterCities.firstWhere((c) => c.name == 'Dhaka');
  final newYork = starterCities.firstWhere((c) => c.name == 'New York');

  test('skips past reminder times and preserves 7-day horizon with unique IDs', () {
    // 10:00 AM local Dhaka (04:00 UTC) -> Fajr is past, Dhuhr..Isha upcoming
    final now = DateTime.utc(2026, 12, 9, 4, 0);
    final planned = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );

    expect(planned, isNotEmpty);

    // Every fireAt must be strictly after now
    for (final item in planned) {
      expect(item.fireAt.toUtc().isAfter(now), isTrue);
    }

    // All IDs must be strictly unique
    final ids = planned.map((e) => e.id).toSet();
    expect(ids.length, planned.length);

    // Horizon spans up to 7 days from localToday
    final maxFireDay = planned.last.prayerDay;
    final localToday = dhaka.localDateAt(now);
    expect(maxFireDay.difference(localToday).inDays, lessThanOrEqualTo(6));
  });

  test('skips completed prayers and removes only that prayer reminders', () {
    final now = DateTime.utc(2026, 12, 9, 4, 0);
    final localToday = dhaka.localDateAt(now);

    final allPlanned = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );

    final withoutTodayDhuhr = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (prayer, day) =>
          prayer == 'Dhuhr' && day == localToday,
    );

    final removed = allPlanned
        .where((e) => !withoutTodayDhuhr.any((o) => o.id == e.id))
        .toList();

    expect(removed.length, 2); // windowOpened + endingSoon for today's Dhuhr
    expect(removed.every((e) => e.prayer == 'Dhuhr' && e.prayerDay == localToday), isTrue);
  });

  test('Isha endingSoon equals Islamic midnight and uses past-midnight text', () {
    final now = DateTime.utc(2026, 12, 9, 4, 0);
    final localToday = dhaka.localDateAt(now);
    final schedule = buildPrayerWindowSchedule(
      city: dhaka,
      now: now,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
    );
    final todayIsha = schedule.windows.firstWhere(
      (w) => w.prayer == 'Isha' && w.prayerDay == localToday,
    );

    final planned = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );

    final ishaEnding = planned.firstWhere(
      (e) =>
          e.prayer == 'Isha' &&
          e.prayerDay == localToday &&
          e.kind == ReminderKind.endingSoon,
    );

    expect(ishaEnding.fireAt.toUtc(), todayIsha.islamicMidnight!.toUtc());
    expect(ishaEnding.body, contains('Isha: past midnight · until'));
    expect(ishaEnding.channelId, ReminderStrings.endingSoonChannelId);
  });

  test('uses exact finalZoneStartFor for Maghrib and standard prayers', () {
    final now = DateTime.utc(2026, 12, 9, 4, 0);
    final localToday = dhaka.localDateAt(now);
    final schedule = buildPrayerWindowSchedule(
      city: dhaka,
      now: now,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
    );
    final maghrib = schedule.windows.firstWhere(
      (w) => w.prayer == 'Maghrib' && w.prayerDay == localToday,
    );

    final expectedMaghribEnding = finalZoneStartFor(
      prayerStart: maghrib.start,
      prayerEnd: maghrib.end,
      prayer: maghrib.prayer,
    );

    final planned = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );

    final maghribEnding = planned.firstWhere(
      (e) =>
          e.prayer == 'Maghrib' &&
          e.prayerDay == localToday &&
          e.kind == ReminderKind.endingSoon,
    );

    expect(maghribEnding.fireAt.toUtc(), expectedMaghribEnding.toUtc());
  });

  test('New York DST transition schedules in America/New_York zone accurately', () {
    // Nov 1, 2026 fall-back DST in New York (05:00 UTC = 01:00 EDT -> 00:00 EST)
    final now = DateTime.utc(2026, 11, 1, 5, 0);
    final planned = ReminderPlanner.plan(
      city: newYork,
      calculationMethod: newYork.automaticProfile.method,
      madhab: newYork.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );

    expect(planned, isNotEmpty);
    final nyLoc = tz.getLocation('America/New_York');
    for (final item in planned) {
      expect(item.fireAt.location, nyLoc);
    }
  });

  test('city change recomputes reminder times and settings toggles filter output', () {
    final now = DateTime.utc(2026, 12, 9, 4, 0);

    final dhakaPlanned = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );

    final nyPlanned = ReminderPlanner.plan(
      city: newYork,
      calculationMethod: newYork.automaticProfile.method,
      madhab: newYork.automaticProfile.madhab,
      settings: const ReminderSettings(),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );

    expect(dhakaPlanned.first.fireAt.toUtc(), isNot(nyPlanned.first.fireAt.toUtc()));

    // Master off returns empty
    final masterOff = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(masterEnabled: false),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );
    expect(masterOff, isEmpty);

    // Disable Fajr and endingSoon
    final filtered = ReminderPlanner.plan(
      city: dhaka,
      calculationMethod: dhaka.automaticProfile.method,
      madhab: dhaka.automaticProfile.madhab,
      settings: const ReminderSettings(
        endingSoonEnabled: false,
        perPrayerEnabled: {
          'Fajr': false,
          'Dhuhr': true,
          'Asr': true,
          'Maghrib': true,
          'Isha': true,
        },
      ),
      now: now,
      isPrayerCompleted: (_, _) => false,
    );
    expect(filtered.any((e) => e.prayer == 'Fajr'), isFalse);
    expect(filtered.any((e) => e.kind == ReminderKind.endingSoon), isFalse);
    expect(filtered.every((e) => e.kind == ReminderKind.windowOpened), isTrue);
  });

  test('ID scheme is deterministic and unique across all 8 dayIndex x 5 prayers x 2 kinds', () {
    final ids = <int>{};
    for (var day = 0; day <= ReminderPlanner.horizonDays; day++) {
      for (final prayer in reminderPrayerOrder) {
        for (final kind in ReminderKind.values) {
          ids.add(
            ReminderPlanner.buildId(dayIndex: day, prayer: prayer, kind: kind),
          );
        }
      }
    }
    expect(ids.length, 8 * 5 * 2);
  });
}
