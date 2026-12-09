import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../prayer/prayer_schedule.dart';
import 'reminder_planner.dart';
import 'reminder_strings.dart';

class ReminderScheduler {
  ReminderScheduler._();

  static final ReminderScheduler instance = ReminderScheduler._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _notificationsEnabled = true;
  bool _exactAlarmsAllowed = true;
  final Map<String, List<int>> _scheduledIdsByPrayerKey = {};

  bool get notificationsEnabled => _notificationsEnabled;
  bool get exactAlarmsAllowed => _exactAlarmsAllowed;

  Future<void> initialize() async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (_) {
      // Fallback safely to UTC/default tz.local on unsupported test/desktop targets.
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    try {
      await _plugin.initialize(settings: initSettings);
      await _ensureAndroidChannels();
      await refreshPermissionStatus();
    } catch (_) {
      // Graceful no-op in widget tests or unsupported platforms.
    }

    _initialized = true;
  }

  Future<void> _ensureAndroidChannels() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        ReminderStrings.windowOpenedChannelId,
        ReminderStrings.windowOpenedChannelName,
        description: ReminderStrings.windowOpenedChannelDescription,
        importance: Importance.defaultImportance,
      ),
    );
    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        ReminderStrings.endingSoonChannelId,
        ReminderStrings.endingSoonChannelName,
        description: ReminderStrings.endingSoonChannelDescription,
        importance: Importance.high,
      ),
    );
  }

  Future<void> refreshPermissionStatus() async {
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        _notificationsEnabled =
            await androidPlugin.areNotificationsEnabled() ?? true;
        _exactAlarmsAllowed =
            await androidPlugin.canScheduleExactNotifications() ?? true;
      }
    } catch (_) {
      // Ignore in test environments.
    }
  }

  Future<bool> requestPermissionsAfterOnboarding() async {
    await initialize();
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final granted =
            await androidPlugin.requestNotificationsPermission() ?? true;
        _notificationsEnabled = granted;
        final canExact =
            await androidPlugin.canScheduleExactNotifications() ?? true;
        if (!canExact && granted) {
          await androidPlugin.requestExactAlarmsPermission();
        }
        await refreshPermissionStatus();
        return granted;
      }

      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        final granted = await iosPlugin.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            true;
        _notificationsEnabled = granted;
        return granted;
      }
    } catch (_) {
      // Ignore in test environments.
    }
    return true;
  }

  Future<bool> requestExactAlarmPermission() async {
    await initialize();
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestExactAlarmsPermission();
        await refreshPermissionStatus();
        return _exactAlarmsAllowed;
      }
    } catch (_) {}
    return false;
  }

  Future<void> syncAll({
    required PrayerCity city,
    required PrayerCalculationMethod calculationMethod,
    required Madhab madhab,
    required ReminderSettings settings,
    required DateTime now,
    required bool Function(String prayer, DateTime prayerDay) isPrayerCompleted,
  }) async {
    await initialize();
    await refreshPermissionStatus();

    try {
      await _plugin.cancelAll();
    } catch (_) {
      return;
    }

    _scheduledIdsByPrayerKey.clear();

    if (!settings.masterEnabled) return;

    final planned = ReminderPlanner.plan(
      city: city,
      calculationMethod: calculationMethod,
      madhab: madhab,
      settings: settings,
      now: now,
      isPrayerCompleted: isPrayerCompleted,
    );

    final scheduleMode = _exactAlarmsAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    for (final item in planned) {
      final key = _prayerKey(item.prayer, item.prayerDay);
      _scheduledIdsByPrayerKey.putIfAbsent(key, () => []).add(item.id);
      await _scheduleOne(item, scheduleMode);
    }
  }

  Future<void> cancelForPrayer(String prayer, DateTime prayerDay) async {
    final key = _prayerKey(prayer, prayerDay);
    final ids = _scheduledIdsByPrayerKey.remove(key);
    if (ids == null || ids.isEmpty) return;

    for (final id in ids) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {}
    }
  }

  Future<void> _scheduleOne(
    PlannedReminder item,
    AndroidScheduleMode scheduleMode,
  ) async {
    final isEnding = item.kind == ReminderKind.endingSoon;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        item.channelId,
        isEnding
            ? ReminderStrings.endingSoonChannelName
            : ReminderStrings.windowOpenedChannelName,
        channelDescription: isEnding
            ? ReminderStrings.endingSoonChannelDescription
            : ReminderStrings.windowOpenedChannelDescription,
        importance: isEnding ? Importance.high : Importance.defaultImportance,
        priority: isEnding ? Priority.high : Priority.defaultPriority,
      ),
      iOS: const DarwinNotificationDetails(),
    );

    try {
      await _plugin.zonedSchedule(
        id: item.id,
        title: item.title,
        body: item.body,
        scheduledDate: item.fireAt,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
      );
    } catch (_) {
      // Ignore on platforms where zonedSchedule isn't implemented (e.g. tests).
    }
  }

  Future<void> scheduleDemo() async {
    if (kReleaseMode) return;
    await initialize();
    await refreshPermissionStatus();

    final now = tz.TZDateTime.now(tz.local);
    final scheduleMode = _exactAlarmsAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    await _scheduleOne(
      PlannedReminder(
        id: 99001,
        fireAt: now.add(const Duration(minutes: 1)),
        prayer: 'Dhuhr',
        prayerDay: DateTime.utc(now.year, now.month, now.day),
        kind: ReminderKind.windowOpened,
        title: ReminderStrings.windowOpenedTitle('Dhuhr (Demo)'),
        body: ReminderStrings.windowOpenedBody('Dhuhr', '3:39 PM'),
        channelId: ReminderStrings.windowOpenedChannelId,
      ),
      scheduleMode,
    );

    await _scheduleOne(
      PlannedReminder(
        id: 99002,
        fireAt: now.add(const Duration(minutes: 2)),
        prayer: 'Dhuhr',
        prayerDay: DateTime.utc(now.year, now.month, now.day),
        kind: ReminderKind.endingSoon,
        title: ReminderStrings.endingSoonTitle('Dhuhr (Demo)'),
        body: ReminderStrings.endingSoonBody(
          prayer: 'Dhuhr',
          minutesLeft: 30,
          untilTime: '3:39 PM',
        ),
        channelId: ReminderStrings.endingSoonChannelId,
      ),
      scheduleMode,
    );
  }

  Future<List<PendingNotificationRequest>> pendingReminders() async {
    await initialize();
    try {
      return await _plugin.pendingNotificationRequests();
    } catch (_) {
      return const [];
    }
  }

  String _prayerKey(String prayer, DateTime prayerDay) =>
      '${prayerDay.toIso8601String().substring(0, 10)}_$prayer';
}
