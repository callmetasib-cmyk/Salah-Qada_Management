import 'package:adhan_dart/adhan_dart.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../prayer/prayer_schedule.dart';
import '../prayer/prayer_tier.dart';
import 'reminder_strings.dart';

enum ReminderKind { windowOpened, endingSoon }

const reminderPrayerOrder = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

class ReminderSettings {
  const ReminderSettings({
    this.masterEnabled = true,
    this.windowOpenedEnabled = true,
    this.endingSoonEnabled = true,
    this.perPrayerEnabled = const {
      'Fajr': true,
      'Dhuhr': true,
      'Asr': true,
      'Maghrib': true,
      'Isha': true,
    },
  });

  final bool masterEnabled;
  final bool windowOpenedEnabled;
  final bool endingSoonEnabled;
  final Map<String, bool> perPrayerEnabled;

  bool isPrayerEnabled(String prayer) => perPrayerEnabled[prayer] ?? true;

  ReminderSettings copyWith({
    bool? masterEnabled,
    bool? windowOpenedEnabled,
    bool? endingSoonEnabled,
    Map<String, bool>? perPrayerEnabled,
  }) {
    return ReminderSettings(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      windowOpenedEnabled: windowOpenedEnabled ?? this.windowOpenedEnabled,
      endingSoonEnabled: endingSoonEnabled ?? this.endingSoonEnabled,
      perPrayerEnabled: perPrayerEnabled ?? this.perPrayerEnabled,
    );
  }
}

class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.fireAt,
    required this.prayer,
    required this.prayerDay,
    required this.kind,
    required this.title,
    required this.body,
    required this.channelId,
  });

  /// Deterministic ID scheme:
  /// `dayIndex * 100 + prayerIndex * 10 + kind.index`
  /// where `dayIndex` is 0..7 (from start day), `prayerIndex` is 0..4
  /// (Fajr=0, Dhuhr=1, Asr=2, Maghrib=3, Isha=4), and `kind.index` is 0..1.
  final int id;
  final tz.TZDateTime fireAt;
  final String prayer;
  final DateTime prayerDay;
  final ReminderKind kind;
  final String title;
  final String body;
  final String channelId;
}

class ReminderPlanner {
  const ReminderPlanner._();

  static const int horizonDays = 7;

  /// Deterministic notification ID for a given day offset, prayer, and kind.
  /// Scheme: `dayIndex * 100 + prayerIndex * 10 + kind.index`.
  static int buildId({
    required int dayIndex,
    required String prayer,
    required ReminderKind kind,
  }) {
    final prayerIndex = reminderPrayerOrder.indexOf(prayer);
    assert(prayerIndex >= 0, 'Unknown prayer: $prayer');
    return dayIndex * 100 + prayerIndex * 10 + kind.index;
  }

  static List<PlannedReminder> plan({
    required PrayerCity city,
    required PrayerCalculationMethod calculationMethod,
    required Madhab madhab,
    required ReminderSettings settings,
    required DateTime now,
    required bool Function(String prayer, DateTime prayerDay) isPrayerCompleted,
    bool includeStartSafetyMargin = true,
  }) {
    if (!settings.masterEnabled) return const [];
    if (!settings.windowOpenedEnabled && !settings.endingSoonEnabled) {
      return const [];
    }

    final nowUtc = now.toUtc();
    final localToday = city.localDateAt(nowUtc);
    // Start 1 prayer day earlier so an active post-midnight Isha from yesterday
    // still gets its endingSoon reminder if Islamic midnight hasn't passed yet.
    final rangeStart = DateTime.utc(
      localToday.year,
      localToday.month,
      localToday.day - 1,
    );
    final windows = buildPrayerWindowsForRange(
      city: city,
      startPrayerDay: rangeStart,
      days: horizonDays + 1,
      calculationMethod: calculationMethod,
      madhab: madhab,
      includeStartSafetyMargin: includeStartSafetyMargin,
    );

    final location = _resolveLocation(city);
    final planned = <PlannedReminder>[];

    for (final window in windows) {
      if (!settings.isPrayerEnabled(window.prayer)) continue;
      if (isPrayerCompleted(window.prayer, window.prayerDay)) continue;

      final dayIndex = window.prayerDay.difference(rangeStart).inDays;
      if (dayIndex < 0 || dayIndex > horizonDays) continue;

      final untilFormatted = _formatLocalTime(city.toLocalTime(window.end));

      if (settings.windowOpenedEnabled && window.start.isAfter(nowUtc)) {
        planned.add(
          PlannedReminder(
            id: buildId(
              dayIndex: dayIndex,
              prayer: window.prayer,
              kind: ReminderKind.windowOpened,
            ),
            fireAt: tz.TZDateTime.from(window.start, location),
            prayer: window.prayer,
            prayerDay: window.prayerDay,
            kind: ReminderKind.windowOpened,
            title: ReminderStrings.windowOpenedTitle(window.prayer),
            body: ReminderStrings.windowOpenedBody(
              window.prayer,
              untilFormatted,
            ),
            channelId: ReminderStrings.windowOpenedChannelId,
          ),
        );
      }

      if (settings.endingSoonEnabled) {
        final endingUtc = finalZoneStartFor(
          prayerStart: window.start,
          prayerEnd: window.end,
          prayer: window.prayer,
          islamicMidnight: window.islamicMidnight,
        );
        if (endingUtc.isAfter(nowUtc)) {
          final minutesLeft = window.end.difference(endingUtc).inMinutes;
          final body = window.prayer == 'Isha'
              ? ReminderStrings.ishaPastMidnightBody(untilFormatted)
              : ReminderStrings.endingSoonBody(
                  prayer: window.prayer,
                  minutesLeft: minutesLeft,
                  untilTime: untilFormatted,
                );
          planned.add(
            PlannedReminder(
              id: buildId(
                dayIndex: dayIndex,
                prayer: window.prayer,
                kind: ReminderKind.endingSoon,
              ),
              fireAt: tz.TZDateTime.from(endingUtc, location),
              prayer: window.prayer,
              prayerDay: window.prayerDay,
              kind: ReminderKind.endingSoon,
              title: ReminderStrings.endingSoonTitle(window.prayer),
              body: body,
              channelId: ReminderStrings.endingSoonChannelId,
            ),
          );
        }
      }
    }

    planned.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    return planned;
  }

  static tz.Location _resolveLocation(PrayerCity city) {
    if (city.isGps || city.timeZone == 'local') {
      return tz.local;
    }
    try {
      return tz.getLocation(city.timeZone);
    } catch (_) {
      tzdata.initializeTimeZones();
      return tz.getLocation(city.timeZone);
    }
  }

  static String _formatLocalTime(DateTime localTime) {
    final hour = localTime.hour == 0 || localTime.hour == 12
        ? 12
        : localTime.hour % 12;
    final minute = localTime.minute.toString().padLeft(2, '0');
    final period = localTime.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
}
