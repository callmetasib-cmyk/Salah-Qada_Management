import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';

import 'prayer_schedule.dart';
import '../reminders/reminder_planner.dart';
import '../storage/local_database.dart';

enum QadaPlanMode {
  fixedDeadline,
  steadyPace,
}

class QadaItem {
  QadaItem({
    required this.prayer,
    required this.date,
    required this.missedAt,
    required this.source,
    this.recordId,
    this.isMadeUp = false,
    this.isDismissed = false,
  });

  final String prayer;
  final String date;
  final DateTime missedAt;
  final String source;
  final int? recordId;
  bool isMadeUp;
  bool isDismissed;

  bool get isManual => source == 'manual';
}

class CompletedPrayer {
  const CompletedPrayer({
    required this.prayer,
    required this.prayerDay,
    required this.completedAt,
    required this.isQada,
    this.source = 'current',
  });

  final String prayer;
  final String prayerDay;
  final DateTime completedAt;
  final bool isQada;
  final String source;
}

class PrayerTrackerState extends ChangeNotifier {
  static final PrayerTrackerState instance = PrayerTrackerState._();
  PrayerTrackerState._() : _database = LocalDatabase(), _clock = DateTime.now;

  @visibleForTesting
  PrayerTrackerState.forTesting(
    this._database, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Map<String, bool> _completedPrayers = {};
  final List<QadaItem> _qadaList = [];
  final LocalDatabase _database;
  final DateTime Function() _clock;
  bool _isInitialized = false;
  bool _isSyncing = false;
  Future<void>? _initialization;
  String? _lastHistoricalSyncKey;

  DateTime? _targetCompletionDate;
  DateTime? _planStartDate;
  DateTime? _trackingStartedAt;
  DateTime? _activePrayerDay;
  QadaPlanMode _planMode = QadaPlanMode.steadyPace;
  ReminderSettings _reminderSettings = const ReminderSettings();
  final Map<String, String> _customPairings = {}; // Qada prayer -> Assigned Current prayer
  final Map<String, int> _steadyPaceByPrayer = {};
  final Map<String, int> _completedPlanQadaByPrayerDay = {};

  DateTime? get targetCompletionDate => _targetCompletionDate;
  DateTime? get planStartDate => _planStartDate;
  DateTime get currentPrayerDay => _currentPrayerDay();
  ReminderSettings get reminderSettings => _reminderSettings;
  QadaPlanMode get planMode => _planMode;
  Map<String, String> get customPairings => Map.unmodifiable(_customPairings);

  List<QadaItem> get qadaList => List.unmodifiable(_qadaList);
  int get totalPendingQada => _qadaList
      .where((item) => !item.isMadeUp && !item.isDismissed)
      .length;

  DateTime? get estimatedCompletionDate {
    final targetDate = _targetCompletionDate;
    if (targetDate == null || _planMode != QadaPlanMode.steadyPace) {
      return targetDate;
    }

    var estimate = DateTime(targetDate.year, targetDate.month, targetDate.day);
    final prayerDay = _currentPrayerDay();
    final today = DateTime(prayerDay.year, prayerDay.month, prayerDay.day);
    final plannedStart = _planStartDate == null
        ? today
        : DateTime(
            _planStartDate!.year,
            _planStartDate!.month,
            _planStartDate!.day,
          );
    final startDate = plannedStart.isAfter(today) ? plannedStart : today;
    const prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
    for (final prayer in prayers) {
      final pending = getPendingCountFor(prayer);
      if (pending == 0) continue;

      final pace = _steadyPaceByPrayer[prayer] ?? 1;
      final neededDays = (pending / pace).ceil();
      final prayerEstimate = startDate.add(Duration(days: neededDays - 1));
      if (prayerEstimate.isAfter(estimate)) {
        estimate = prayerEstimate;
      }
    }
    return estimate;
  }

  Future<void> initialize() async {
    if (_isInitialized) return;
    if (_initialization != null) return _initialization!;
    try {
      _initialization = _loadFromDatabase();
      await _initialization!;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _loadFromDatabase() async {
    final records = await _database.getAllRecords();
    final automaticRecords = <String, PrayerRecord>{};

    for (final record in records) {
      if (record.source == 'automatic') {
        final key = '${record.prayerDay}_${record.prayer}';
        final existing = automaticRecords[key];
        if (existing == null) {
          automaticRecords[key] = record;
        } else if (record.completed && !existing.completed) {
          await _database.deleteRecord(existing.id);
          automaticRecords[key] = record;
        } else {
          await _database.deleteRecord(record.id);
        }
        continue;
      }

      if (record.source == 'manual') {
        _qadaList.add(
          QadaItem(
            prayer: record.prayer,
            date: record.prayerDay,
            missedAt: record.createdAt,
            source: record.source,
            recordId: record.id,
            isMadeUp: record.completed,
            isDismissed: record.dismissed,
          ),
        );
      }
    }

    final completedQadaKeys = automaticRecords.values
        .where((r) => r.completed)
        .map((r) => '${r.prayerDay}_${r.prayer}')
        .toSet();

    for (final record in records) {
      if (record.source == 'current') {
        final key = '${record.prayerDay}_${record.prayer}';
        if (completedQadaKeys.contains(key) && record.completed) {
          await _database.setCompleted(record.id, false, null);
          _completedPrayers[key] = true;
          continue;
        }
        _completedPrayers[key] = record.completed;
      }
    }

    for (final record in automaticRecords.values) {
      if (record.completed) {
        _completedPrayers['${record.prayerDay}_${record.prayer}'] = true;
      }
      _qadaList.add(
        QadaItem(
          prayer: record.prayer,
          date: record.prayerDay,
          missedAt: record.createdAt,
          source: record.source,
          recordId: record.id,
          isMadeUp: record.completed,
          isDismissed: record.dismissed,
        ),
      );
    }

    final targetDateStr = await _database.getSetting('qada_target_date');
    final hasTargetDate = targetDateStr != null && targetDateStr.isNotEmpty;
    if (hasTargetDate) {
      _targetCompletionDate = DateTime.tryParse(targetDateStr);
    }
    final planStartDateStr = await _database.getSetting('qada_plan_start_date');
    if (planStartDateStr != null && planStartDateStr.isNotEmpty) {
      _planStartDate = DateTime.tryParse(planStartDateStr);
    }
    final planMode = await _database.getSetting('qada_plan_mode');
    _planMode =
        hasTargetDate && planMode == QadaPlanMode.fixedDeadline.name
        ? QadaPlanMode.fixedDeadline
        : QadaPlanMode.steadyPace;
    const prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
    for (final prayer in prayers) {
      final pace = await _database.getSetting('qada_pace_$prayer');
      final parsedPace = int.tryParse(pace ?? '');
      if (parsedPace != null && parsedPace > 0) {
        _steadyPaceByPrayer[prayer] = parsedPace;
      }
    }
    final trackingStartedStr = await _database.getSetting('tracking_started_at');
    if (trackingStartedStr != null && trackingStartedStr.isNotEmpty) {
      _trackingStartedAt = DateTime.tryParse(trackingStartedStr)?.toUtc();
    }
    for (final p in prayers) {
      final pairedWith = await _database.getSetting('pairing_$p');
      if (pairedWith != null && pairedWith.isNotEmpty) {
        _customPairings[p] = pairedWith;
      }
    }

    final masterRem = await _database.getSetting('reminder_master');
    final openedRem = await _database.getSetting('reminder_opened');
    final endingRem = await _database.getSetting('reminder_ending');
    final perPrayerRem = <String, bool>{};
    for (final p in prayers) {
      final val = await _database.getSetting('reminder_prayer_$p');
      perPrayerRem[p] = val != 'false';
    }
    _reminderSettings = ReminderSettings(
      masterEnabled: masterRem != 'false',
      windowOpenedEnabled: openedRem != 'false',
      endingSoonEnabled: endingRem != 'false',
      perPrayerEnabled: perPrayerRem,
    );

    final completedRecords = await _database.getCompletedRecords();
    for (final cr in completedRecords) {
      if (cr.source != 'current' && cr.completedAt != null) {
        final planDay = cr.planDay ??
            cr.completedAt!.toLocal().toIso8601String().substring(0, 10);
        final assignedCurrent = getAssignedCurrentPrayer(cr.prayer);
        final key = '${planDay}_${assignedCurrent}_${cr.prayer}';
        _completedPlanQadaByPrayerDay[key] =
            (_completedPlanQadaByPrayerDay[key] ?? 0) + 1;
      }
    }

    _isInitialized = true;
    notifyListeners();
  }

  String getAssignedCurrentPrayer(String qadaPrayer) {
    return _customPairings[qadaPrayer] ?? qadaPrayer;
  }

  Future<void> setTargetCompletionDate(
    DateTime? targetDate, {
    DateTime? startDate,
    QadaPlanMode? mode,
  }) async {
    final nextMode = targetDate == null
        ? QadaPlanMode.fixedDeadline
        : mode ?? _planMode;
    final normalizedTarget = targetDate == null
        ? null
        : DateTime(targetDate.year, targetDate.month, targetDate.day);
    final normalizedStart = startDate == null
        ? _planStartDate
        : DateTime(startDate.year, startDate.month, startDate.day);
    final paceNeedsReset = nextMode != _planMode ||
        !_sameDate(normalizedTarget, _targetCompletionDate) ||
        !_sameDate(normalizedStart, _planStartDate);

    _targetCompletionDate = normalizedTarget;
    _planMode = nextMode;
    if (normalizedTarget == null) {
      _planStartDate = null;
      _planMode = QadaPlanMode.steadyPace;
      await _database.setSetting('qada_target_date', '');
      await _database.setSetting('qada_plan_start_date', '');
      await _database.setSetting('qada_plan_mode', _planMode.name);
      await _clearSteadyPaces();
    } else {
      _planStartDate = normalizedStart;
      await _database.setSetting('qada_target_date', normalizedTarget.toIso8601String());
      await _database.setSetting('qada_plan_mode', _planMode.name);
      if (normalizedStart != null) {
        await _database.setSetting(
          'qada_plan_start_date',
          normalizedStart.toIso8601String(),
        );
      }
      if (_planMode == QadaPlanMode.steadyPace && paceNeedsReset) {
        await _saveSteadyPaces(normalizedTarget);
      } else if (_planMode != QadaPlanMode.steadyPace) {
        await _clearSteadyPaces();
      }
    }
    notifyListeners();
  }

  bool _sameDate(DateTime? first, DateTime? second) {
    if (first == null || second == null) return first == second;
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  Future<void> _saveSteadyPaces(DateTime targetDate) async {
    final effectiveStart = _effectiveStartDateFor();
    final remainingDays =
        DateTime.utc(targetDate.year, targetDate.month, targetDate.day)
            .difference(
              DateTime.utc(
                effectiveStart.year,
                effectiveStart.month,
                effectiveStart.day,
              ),
            )
            .inDays +
        1;

    const prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
    _steadyPaceByPrayer.clear();
    for (final prayer in prayers) {
      final pending = getPendingCountFor(prayer);
      if (pending == 0) {
        await _database.setSetting('qada_pace_$prayer', '');
        continue;
      }

      final pace = remainingDays <= 0
          ? pending
          : (pending / remainingDays).ceil().clamp(1, pending);
      _steadyPaceByPrayer[prayer] = pace;
      await _database.setSetting('qada_pace_$prayer', '$pace');
    }
  }

  Future<void> _clearSteadyPaces() async {
    _steadyPaceByPrayer.clear();
    for (final prayer in const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
      await _database.setSetting('qada_pace_$prayer', '');
    }
  }

  Future<void> setPrayerPairing(String qadaPrayer, String assignedCurrentPrayer) async {
    if (assignedCurrentPrayer == qadaPrayer) {
      _customPairings.remove(qadaPrayer);
      await _database.setSetting('pairing_$qadaPrayer', '');
    } else {
      _customPairings[qadaPrayer] = assignedCurrentPrayer;
      await _database.setSetting('pairing_$qadaPrayer', assignedCurrentPrayer);
    }
    notifyListeners();
  }

  /// Effective start date (date-only UTC) for quota math: max(prayer day, plan start).
  DateTime _effectiveStartDateFor({DateTime? nowOverride}) {
    final today = _currentPrayerDay(nowOverride: nowOverride);
    if (_planStartDate == null) return today;
    final start = DateTime.utc(
      _planStartDate!.year,
      _planStartDate!.month,
      _planStartDate!.day,
    );
    return start.isAfter(today) ? start : today;
  }

  DateTime _currentPrayerDay({DateTime? nowOverride}) {
    if (nowOverride == null && _activePrayerDay != null) {
      return DateTime.utc(
        _activePrayerDay!.year,
        _activePrayerDay!.month,
        _activePrayerDay!.day,
      );
    }
    final local = (nowOverride ?? _clock()).toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  String _currentDayKey({DateTime? nowOverride}) =>
      _currentPrayerDay(nowOverride: nowOverride)
          .toIso8601String()
          .substring(0, 10);

  bool isPlanScheduledForToday([DateTime? nowOverride]) {
    if (_planStartDate == null) return true;
    final today = _currentPrayerDay(nowOverride: nowOverride);
    final start = DateTime.utc(
      _planStartDate!.year,
      _planStartDate!.month,
      _planStartDate!.day,
    );
    return !today.isBefore(start);
  }

  int getPendingCountFor(String prayer) {
    return _qadaList
        .where(
          (item) =>
              !item.isMadeUp && !item.isDismissed && item.prayer == prayer,
        )
        .length;
  }

  int getDailyQuotaFor(String qadaPrayer, {DateTime? nowOverride}) {
    final pending = getPendingCountFor(qadaPrayer);
    if (pending == 0) return 0;
    if (_planMode == QadaPlanMode.steadyPace) {
      return (_steadyPaceByPrayer[qadaPrayer] ?? 1).clamp(1, pending);
    }
    if (_targetCompletionDate == null) return 1;

    final startDate = _effectiveStartDateFor(nowOverride: nowOverride);
    final targetDate = DateTime.utc(
      _targetCompletionDate!.year,
      _targetCompletionDate!.month,
      _targetCompletionDate!.day,
    );
    final remainingDays = targetDate.difference(startDate).inDays + 1;
    if (remainingDays <= 0) return pending;
    return (pending / remainingDays).ceil().clamp(1, pending);
  }

  int getTodayCompletedPlanQadaCount(String currentPrayer, String qadaPrayer) {
    final todayStr = _currentDayKey();
    return _completedPlanQadaByPrayerDay[
            '${todayStr}_${currentPrayer}_$qadaPrayer'] ??
        0;
  }

  bool isPlanQadaDoneForToday(String currentPrayer, String qadaPrayer) {
    final completedCount = getTodayCompletedPlanQadaCount(currentPrayer, qadaPrayer);
    final quota = getDailyQuotaFor(qadaPrayer);
    final pending = getPendingCountFor(qadaPrayer);
    return completedCount >= quota || pending == 0;
  }

  List<String> getScheduledQadaFor(String currentPrayer) {
    const prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
    final result = <String>[];
    final activeToday = isPlanScheduledForToday();
    for (final qadaPrayer in prayers) {
      if (getAssignedCurrentPrayer(qadaPrayer) == currentPrayer) {
        if (getTodayCompletedPlanQadaCount(currentPrayer, qadaPrayer) > 0 ||
            (activeToday && getPendingCountFor(qadaPrayer) > 0)) {
          result.add(qadaPrayer);
        }
      }
    }
    return result;
  }

  Future<void> completePlanQada(String currentPrayer, String qadaPrayer, {int count = 1}) async {
    // Find the oldest uncompleted QadaItems for qadaPrayer up to count
    final itemsToComplete = _qadaList
        .where(
          (element) =>
              !element.isMadeUp &&
              !element.isDismissed &&
              element.prayer == qadaPrayer,
        )
        .take(count)
        .toList();

    for (final item in itemsToComplete) {
      await completeQadaItem(item);
    }
  }

  Future<String?> getThemeMode() => _database.getSetting('theme_mode');

  Future<void> setThemeMode(String mode) {
    return _database.setSetting('theme_mode', mode);
  }

  Future<void> setSelectedCity(String cityName) {
    return _database.setSetting('selected_city', cityName);
  }

  Future<String?> getSelectedCity() => _database.getSetting('selected_city');

  Future<void> saveGpsCity(PrayerCity city) async {
    await _database.setSetting('use_gps_location', 'true');
    await _database.setSetting('gps_city_name', city.name);
    await _database.setSetting('gps_lat', city.coordinates.latitude.toString());
    await _database.setSetting('gps_lng', city.coordinates.longitude.toString());
    await _database.setSetting('gps_time_zone', city.timeZone);
    await _database.setSetting('gps_country_code', city.countryCode);
  }

  Future<void> clearGpsCity() {
    return _database.setSetting('use_gps_location', 'false');
  }

  Future<PrayerCity?> getSavedGpsCity() async {
    final enabled = await _database.getSetting('use_gps_location');
    if (enabled != 'true') return null;
    final name = await _database.getSetting('gps_city_name');
    final latStr = await _database.getSetting('gps_lat');
    final lngStr = await _database.getSetting('gps_lng');
    final timeZone = await _database.getSetting('gps_time_zone');
    final countryCode = await _database.getSetting('gps_country_code');
    final lat = double.tryParse(latStr ?? '');
    final lng = double.tryParse(lngStr ?? '');
    if (name == null || name.isEmpty || lat == null || lng == null) {
      return null;
    }
    return PrayerCity(
      name: name,
      coordinates: Coordinates(lat, lng),
      timeZone: timeZone ?? 'local',
      countryCode: (countryCode == null || countryCode.isEmpty) ? 'US' : countryCode,
      isGps: true,
    );
  }

  Future<void> setSettingsMode(String mode) {
    return _database.setSetting('settings_mode', mode);
  }

  Future<String?> getSettingsMode() => _database.getSetting('settings_mode');

  Future<void> setCalculationMethod(String method) {
    return _database.setSetting('manual_calculation_method', method);
  }

  Future<String?> getCalculationMethod() =>
      _database.getSetting('manual_calculation_method');

  Future<void> setMadhab(String madhab) {
    return _database.setSetting('manual_madhab', madhab);
  }

  Future<void> updateReminderSettings(ReminderSettings settings) async {
    _reminderSettings = settings;
    await _database.setSetting(
      'reminder_master',
      settings.masterEnabled ? 'true' : 'false',
    );
    await _database.setSetting(
      'reminder_opened',
      settings.windowOpenedEnabled ? 'true' : 'false',
    );
    await _database.setSetting(
      'reminder_ending',
      settings.endingSoonEnabled ? 'true' : 'false',
    );
    for (final p in reminderPrayerOrder) {
      await _database.setSetting(
        'reminder_prayer_$p',
        settings.isPrayerEnabled(p) ? 'true' : 'false',
      );
    }
    notifyListeners();
  }

  Future<String?> getMadhab() => _database.getSetting('manual_madhab');

  Future<bool> isFirstLaunchCompleted() async {
    final value = await _database.getSetting('first_launch_completed');
    return value == 'true';
  }

  Future<void> setFirstLaunchCompleted({DateTime? startedAt}) async {
    final cutoff = (startedAt ?? _clock()).toUtc();
    _trackingStartedAt = cutoff;
    await _database.setSetting('first_launch_completed', 'true');
    await _database.setSetting(
      'tracking_started_at',
      cutoff.toIso8601String(),
    );
  }

  Future<void> resetTodayCompletions() async {
    final nowStr = _currentDayKey();
    _completedPrayers.removeWhere((key, _) => key.startsWith(nowStr));

    final records = await _database.getAllRecords();
    for (final r in records) {
      if (r.source == 'current' && r.prayerDay == nowStr && r.completed) {
        await _database.setCompleted(r.id, false, null);
      }
    }
    notifyListeners();
  }

  Future<List<CompletedPrayer>> completedHistory() async {
    final records = await _database.getCompletedRecords();
    return [
      for (final record in records)
        if (record.completedAt != null)
          CompletedPrayer(
            prayer: record.prayer,
            prayerDay: record.prayerDay,
            completedAt: record.completedAt!,
            isQada: record.source != 'current',
            source: record.source,
          ),
    ];
  }

  String _prayerKey(String prayer, DateTime prayerDay) =>
      '${prayerDay.toIso8601String().substring(0, 10)}_$prayer';

  String _clearedAutomaticQadaSettingKey(String prayer, String date) =>
      'qada_cleared_${date}_$prayer';

  bool isPrayerDone(String prayer, DateTime prayerDay) {
    return _completedPrayers[_prayerKey(prayer, prayerDay)] ?? false;
  }

  Future<void> togglePrayer(
    String prayer,
    DateTime prayerDay, [
    PrayerStatus? status,
  ]) async {
    // Only the active prayer can be toggled directly. Missed prayers use the
    // explicit confirmation flow.
    if (status != null && status != PrayerStatus.current) return;

    final key = _prayerKey(prayer, prayerDay);
    final current = _completedPrayers[key] ?? false;
    _completedPrayers[key] = !current;
    await _saveCurrentPrayer(
      prayer: prayer,
      prayerDay: prayerDay,
      completed: !current,
    );

    // If marked done, remove from pending Qada for today if present
    if (!current) {
      final dateStr = prayerDay.toIso8601String().substring(0, 10);
      await _removePendingAutomaticQada(prayer, dateStr);
    }
    notifyListeners();
  }

  Future<void> markMissedPrayerDone(String prayer, DateTime prayerDay) async {
    final key = _prayerKey(prayer, prayerDay);
    _completedPrayers[key] = true;
    await _saveCurrentPrayer(
      prayer: prayer,
      prayerDay: prayerDay,
      completed: true,
    );
    final dateStr = prayerDay.toIso8601String().substring(0, 10);
    await _removePendingAutomaticQada(prayer, dateStr);
    notifyListeners();
  }

  Future<void> markMissedPrayerLate(String prayer, DateTime prayerDay) async {
    final key = _prayerKey(prayer, prayerDay);
    _completedPrayers[key] = true;

    final dateStr = prayerDay.toIso8601String().substring(0, 10);

    // If there is any 'current' record for this prayer today, ensure it is NOT marked completed
    final currentRecord = await _database.findRecord(
      prayer: prayer,
      prayerDay: dateStr,
      source: 'current',
    );
    if (currentRecord != null && currentRecord.completed) {
      await _database.setCompleted(currentRecord.id, false, null);
    }

    final matching = _qadaList
        .where((item) => item.prayer == prayer && item.date == dateStr)
        .firstOrNull;

    if (matching != null) {
      if (matching.isDismissed) {
        matching.isDismissed = false;
        if (matching.recordId != null) {
          await _database.setDismissed(matching.recordId!, false);
        }
      }
      await completeQadaItem(matching);
    } else {
      final now = DateTime.now();
      final id = await _database.insertRecord(
        prayer: prayer,
        prayerDay: dateStr,
        source: 'automatic',
        createdAt: now,
        completed: true,
        completedAt: now,
      );
      _qadaList.add(
        QadaItem(
          prayer: prayer,
          date: dateStr,
          missedAt: now,
          source: 'automatic',
          recordId: id,
          isMadeUp: true,
        ),
      );
    }
    notifyListeners();
  }

  Future<void> _removePendingAutomaticQada(String prayer, String date) async {
    final matching = _qadaList
        .where(
          (item) =>
              item.prayer == prayer &&
              item.date == date &&
              item.source == 'automatic' &&
              !item.isMadeUp,
        )
        .toList();
    for (final item in matching) {
      if (item.recordId != null) {
        await _database.deleteRecord(item.recordId!);
      }
      _qadaList.remove(item);
    }
  }

  Future<void> syncWithLiveStatus(
    List<PrayerWindow> displayWindows,
    Map<PrayerWindow, PrayerStatus> statuses, {
    PrayerCity? city,
    PrayerCalculationMethod? calculationMethod,
    Madhab? madhab,
    DateTime? now,
  }) async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      await _syncWithLiveStatus(
        displayWindows,
        statuses,
        city: city,
        calculationMethod: calculationMethod,
        madhab: madhab,
        now: now,
      );
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _syncWithLiveStatus(
    List<PrayerWindow> displayWindows,
    Map<PrayerWindow, PrayerStatus> statuses, {
    PrayerCity? city,
    PrayerCalculationMethod? calculationMethod,
    Madhab? madhab,
    DateTime? now,
  }) async {
    await initialize();
    final firstLaunchDone = await isFirstLaunchCompleted();
    if (!firstLaunchDone) {
      // Clean start: don't auto-log Qada until onboarding is completed or dismissed
      return;
    }
    var changed = false;
    if (displayWindows.isNotEmpty &&
        _activePrayerDay != displayWindows.first.prayerDay) {
      _activePrayerDay = displayWindows.first.prayerDay;
      changed = true;
    }

    final syncNow = (now ?? _clock()).toUtc();
    final windowsToSync = [...displayWindows];
    final statusesToSync = Map<PrayerWindow, PrayerStatus>.from(statuses);
    String? catchUpKey;
    final startedAt = _trackingStartedAt;
    if (city != null &&
        calculationMethod != null &&
        madhab != null &&
        startedAt != null) {
      final currentPrayerDay = city.localDateAt(syncNow);
      catchUpKey = [
        currentPrayerDay.toIso8601String().substring(0, 10),
        displayWindows.isEmpty
            ? ''
            : displayWindows.first.prayerDay.toIso8601String().substring(0, 10),
        city.name,
        city.timeZone,
        city.coordinates.latitude,
        city.coordinates.longitude,
        calculationMethod.name,
        madhab.name,
      ].join('|');

      if (catchUpKey != _lastHistoricalSyncKey) {
        final firstPrayerDay = city.localDateAt(startedAt);
        final days = currentPrayerDay.difference(firstPrayerDay).inDays + 1;
        if (days > 0) {
          final historicalWindows = buildPrayerWindowsForRange(
            city: city,
            startPrayerDay: firstPrayerDay,
            days: days,
            calculationMethod: calculationMethod,
            madhab: madhab,
          );
          for (final window in historicalWindows) {
            if (!window.end.isAfter(syncNow)) {
              windowsToSync.add(window);
              statusesToSync[window] = PrayerStatus.past;
            }
          }
        }
      } else {
        catchUpKey = null;
      }
    }

    for (final window in windowsToSync) {
      final status = statusesToSync[window];
      if (status == PrayerStatus.past) {
        if (_trackingStartedAt != null &&
            !window.end.isAfter(_trackingStartedAt!)) {
          // Do not auto-log windows that ended before onboarding completed.
          continue;
        }
        final key = _prayerKey(window.prayer, window.prayerDay);
        final isDone = _completedPrayers[key] ?? false;
        final dateStr = window.prayerDay.toIso8601String().substring(0, 10);

        if (!isDone) {
          final alreadyLogged = _qadaList.any(
            (q) => q.prayer == window.prayer && q.date == dateStr,
          );
          final wasCleared = !alreadyLogged &&
              await _database.getSetting(
                    _clearedAutomaticQadaSettingKey(window.prayer, dateStr),
                  ) ==
                  'true';
          if (!alreadyLogged) {
            final recordId = await _saveQada(
              prayer: window.prayer,
              prayerDay: dateStr,
              source: 'automatic',
              createdAt: window.end,
              dismissed: wasCleared,
            );
            _qadaList.add(
              QadaItem(
                prayer: window.prayer,
                date: dateStr,
                missedAt: window.end,
                source: 'automatic',
                recordId: recordId,
                isDismissed: wasCleared,
              ),
            );
            changed = true;
          }
        }
      }
    }
    if (catchUpKey != null) {
      _lastHistoricalSyncKey = catchUpKey;
    }
    if (changed) {
      notifyListeners();
    }
  }

  Future<void> completeQadaItem(QadaItem item) async {
    if (item.isMadeUp || item.isDismissed) return;
    final planDay = _currentDayKey();
    item.isMadeUp = true;
    if (item.recordId != null) {
      await _database.setCompleted(
        item.recordId!,
        true,
        DateTime.now(),
        planDay: planDay,
      );
    }
    await _markRelatedPrayerDone(item);

    final assignedCurrent = getAssignedCurrentPrayer(item.prayer);
    final key = '${planDay}_${assignedCurrent}_${item.prayer}';
    _completedPlanQadaByPrayerDay[key] =
        (_completedPlanQadaByPrayerDay[key] ?? 0) + 1;

    notifyListeners();
  }

  Future<void> clearPendingQada() async {
    final pending = _qadaList
        .where((item) => !item.isMadeUp && !item.isDismissed)
        .toList();
    var changed = false;
    try {
      for (final item in pending) {
        if (item.source == 'automatic' && item.recordId != null) {
          await _database.setSetting(
            _clearedAutomaticQadaSettingKey(item.prayer, item.date),
            'true',
          );
          await _database.setDismissed(item.recordId!, true);
          item.isDismissed = true;
        } else if (item.recordId != null) {
          await _database.deleteRecord(item.recordId!);
          _qadaList.remove(item);
        } else {
          _qadaList.remove(item);
        }
        changed = true;
      }
    } finally {
      if (changed) notifyListeners();
    }
  }

  Future<void> _markRelatedPrayerDone(QadaItem item) async {
    if (item.date == 'unknown' || item.date == 'Date not recorded') return;
    final prayerDay = DateTime.tryParse(item.date);
    if (prayerDay == null) return;

    // Satisfy today's screen card without polluting on-time history
    _completedPrayers[_prayerKey(item.prayer, prayerDay)] = true;
  }

  Future<void> addManualQada(String prayer, {int count = 1}) async {
    await initialize();
    if (count <= 0) return;
    final clampedCount = count.clamp(1, 10000);
    final now = DateTime.now();

    final companions = [
      for (var index = 0; index < clampedCount; index++)
        PrayerRecordsCompanion.insert(
          prayer: prayer,
          prayerDay: 'unknown',
          source: 'manual',
          createdAt: now,
        ),
    ];

    final ids = await _database.batchInsertRecords(companions);
    for (final id in ids) {
      _qadaList.add(
        QadaItem(
          prayer: prayer,
          date: 'Date not recorded',
          missedAt: now,
          source: 'manual',
          recordId: id,
        ),
      );
    }
    notifyListeners();
  }

  Future<void> removeManualQada(QadaItem item) async {
    if (!item.isManual || item.recordId == null) return;
    await _database.deleteRecord(item.recordId!);
    _qadaList.remove(item);
    notifyListeners();
  }

  Future<void> _saveCurrentPrayer({
    required String prayer,
    required DateTime prayerDay,
    required bool completed,
  }) async {
    final day = prayerDay.toIso8601String().substring(0, 10);
    final existing = await _database.findRecord(
      prayer: prayer,
      prayerDay: day,
      source: 'current',
    );
    if (existing == null) {
      await _database.insertRecord(
        prayer: prayer,
        prayerDay: day,
        source: 'current',
        createdAt: DateTime.now(),
        completed: completed,
        completedAt: completed ? DateTime.now() : null,
      );
      return;
    }
    await _database.setCompleted(
      existing.id,
      completed,
      completed ? DateTime.now() : null,
    );
  }

  Future<int> _saveQada({
    required String prayer,
    required String prayerDay,
    required String source,
    required DateTime createdAt,
    bool dismissed = false,
  }) async {
    final existing = await _database.findRecord(
      prayer: prayer,
      prayerDay: prayerDay,
      source: source,
    );
    if (existing == null) {
      return _database.insertRecord(
        prayer: prayer,
        prayerDay: prayerDay,
        source: source,
        createdAt: createdAt,
        dismissed: dismissed,
      );
    }
    return existing.id;
  }
}
