import 'package:adhan_dart/adhan_dart.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salah_qada_tracker/prayer/prayer_schedule.dart';
import 'package:salah_qada_tracker/prayer/qada_state.dart';
import 'package:salah_qada_tracker/storage/local_database.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDatabase database;
  late PrayerTrackerState state;

  setUp(() async {
    database = LocalDatabase(NativeDatabase.memory());
    state = PrayerTrackerState.forTesting(database);
    await state.initialize();
  });

  tearDown(() async {
    await database.closeDatabase();
  });

  group('PrayerTrackerState Core Logic', () {
    test('initial state has empty pending qada and no completions', () {
      expect(state.totalPendingQada, 0);
      expect(state.qadaList, isEmpty);
      expect(state.targetCompletionDate, isNull);
      expect(state.planMode, QadaPlanMode.steadyPace);
    });

    test(
      'new plans default to Keep pace and explicitly saved modes persist',
      () async {
        final targetDate = DateTime(2026, 12, 31);
        await state.setTargetCompletionDate(
          targetDate,
          mode: QadaPlanMode.fixedDeadline,
        );

        final reloadedState = PrayerTrackerState.forTesting(database);
        await reloadedState.initialize();
        expect(reloadedState.planMode, QadaPlanMode.fixedDeadline);

        await reloadedState.setTargetCompletionDate(null);
        expect(reloadedState.planMode, QadaPlanMode.steadyPace);
      },
    );

    test('manual Qada creation and removal works accurately', () async {
      await state.addManualQada('Fajr', count: 3);
      expect(state.totalPendingQada, 3);
      expect(state.getPendingCountFor('Fajr'), 3);
      expect(state.getPendingCountFor('Dhuhr'), 0);

      final item = state.qadaList.first;
      expect(item.prayer, 'Fajr');
      expect(item.isManual, isTrue);
      expect(item.isMadeUp, isFalse);

      await state.removeManualQada(item);
      expect(state.totalPendingQada, 2);
      expect(state.getPendingCountFor('Fajr'), 2);
    });

    test('clearing pending Qada preserves completed history', () async {
      await state.addManualQada('Fajr', count: 2);
      await state.completeQadaItem(state.qadaList.first);
      await state.addManualQada('Dhuhr');

      await state.clearPendingQada();

      expect(state.totalPendingQada, 0);
      expect(state.qadaList, hasLength(1));
      expect(state.qadaList.single.isMadeUp, isTrue);
      final history = await state.completedHistory();
      expect(history, hasLength(1));
      expect(history.single.prayer, 'Fajr');
    });

    test('daily quota calculation with target dates and boundaries', () async {
      await state.addManualQada('Fajr', count: 20);
      expect(state.getPendingCountFor('Fajr'), 20);

      // Default without target completion date is 1 per day
      expect(state.getDailyQuotaFor('Fajr'), 1);

      // Target 10 calendar days in future -> 20 / 10 = 2 per day
      final now = DateTime.now();
      final tenDaysFuture = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 9)); // today + 9 days = 10 days
      await state.setTargetCompletionDate(tenDaysFuture);
      expect(state.getDailyQuotaFor('Fajr'), 2);

      // Target today (1 day total) -> all 20 needed
      final todayDate = DateTime(now.year, now.month, now.day);
      await state.setTargetCompletionDate(todayDate);
      expect(state.getDailyQuotaFor('Fajr'), 20);

      // Target in the past -> clamped to total pending
      final pastDate = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 5));
      await state.setTargetCompletionDate(pastDate);
      expect(state.getDailyQuotaFor('Fajr'), 20);

      // 0 pending prayer quota is always 0
      expect(state.getDailyQuotaFor('Dhuhr'), 0);
    });

    test(
      'steady pace preserves quotas and extends the estimated finish date',
      () async {
        var now = DateTime(2026, 1, 1, 12);
        final pacedState = PrayerTrackerState.forTesting(
          database,
          clock: () => now,
        );
        await pacedState.initialize();
        await pacedState.addManualQada('Fajr', count: 35);

        final startDate = DateTime(2026, 1, 1);
        final targetDate = DateTime(2026, 2, 4);
        await pacedState.setTargetCompletionDate(
          targetDate,
          startDate: startDate,
          mode: QadaPlanMode.steadyPace,
        );
        expect(pacedState.getDailyQuotaFor('Fajr'), 1);
        expect(pacedState.estimatedCompletionDate, targetDate);

        // Missing the first day's quota keeps the pace at one and moves the estimate.
        now = DateTime(2026, 1, 2, 12);
        expect(pacedState.getDailyQuotaFor('Fajr'), 1);
        expect(pacedState.estimatedCompletionDate, DateTime(2026, 2, 5));
        expect(pacedState.targetCompletionDate, targetDate);

        // A new prayer type joins at one per day without changing Fajr's saved pace.
        await pacedState.addManualQada('Dhuhr');
        expect(pacedState.getDailyQuotaFor('Dhuhr'), 1);
        expect(pacedState.getDailyQuotaFor('Fajr'), 1);

        final reloaded = PrayerTrackerState.forTesting(
          database,
          clock: () => now,
        );
        await reloaded.initialize();
        expect(reloaded.planMode, QadaPlanMode.steadyPace);
        expect(reloaded.getDailyQuotaFor('Fajr'), 1);
        expect(reloaded.getDailyQuotaFor('Dhuhr'), 1);
        expect(reloaded.estimatedCompletionDate, DateTime(2026, 2, 5));

        // Switching back to a fixed deadline restores deadline-driven quota changes.
        await reloaded.setTargetCompletionDate(
          targetDate,
          startDate: startDate,
          mode: QadaPlanMode.fixedDeadline,
        );
        expect(reloaded.getDailyQuotaFor('Fajr'), 2);
      },
    );

    test('habit stacking and custom prayer pairing', () async {
      expect(state.getAssignedCurrentPrayer('Fajr'), 'Fajr');

      // Pair Qada Fajr with Maghrib
      await state.setPrayerPairing('Fajr', 'Maghrib');
      expect(state.getAssignedCurrentPrayer('Fajr'), 'Maghrib');

      // Reset pairing back to self
      await state.setPrayerPairing('Fajr', 'Fajr');
      expect(state.getAssignedCurrentPrayer('Fajr'), 'Fajr');
    });

    test('partial completion of daily quota', () async {
      await state.addManualQada('Fajr', count: 10);
      final now = DateTime.now();
      // Target 2 calendar days -> quota is ceil(10/2) = 5
      final twoDays = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 1));
      await state.setTargetCompletionDate(twoDays);
      expect(state.getDailyQuotaFor('Fajr'), 5);

      expect(state.getTodayCompletedPlanQadaCount('Fajr', 'Fajr'), 0);
      expect(state.isPlanQadaDoneForToday('Fajr', 'Fajr'), isFalse);

      // Complete 2 out of 5
      await state.completePlanQada('Fajr', 'Fajr', count: 2);
      expect(state.getTodayCompletedPlanQadaCount('Fajr', 'Fajr'), 2);
      expect(state.getPendingCountFor('Fajr'), 8);
      expect(state.isPlanQadaDoneForToday('Fajr', 'Fajr'), isFalse);

      // Complete the remaining 3
      await state.completePlanQada('Fajr', 'Fajr', count: 3);
      expect(state.getTodayCompletedPlanQadaCount('Fajr', 'Fajr'), 5);
      expect(state.getPendingCountFor('Fajr'), 5);
      expect(state.isPlanQadaDoneForToday('Fajr', 'Fajr'), isTrue);
    });

    test(
      'direct completion of Qada item updates daily plan completion',
      () async {
        await state.addManualQada('Dhuhr', count: 5);
        expect(state.getTodayCompletedPlanQadaCount('Dhuhr', 'Dhuhr'), 0);

        final item = state.qadaList.first;
        await state.completeQadaItem(item);

        expect(state.getTodayCompletedPlanQadaCount('Dhuhr', 'Dhuhr'), 1);
        expect(state.getPendingCountFor('Dhuhr'), 4);
      },
    );

    test('syncWithLiveStatus respects onboarding and logs missed past prayers without duplication', () async {
      final city = starterCities.first;
      final today = DateTime.utc(2026, 11, 26);
      final fajrWindow = PrayerWindow(
        prayer: 'Fajr',
        start: DateTime.utc(2026, 11, 26, 5, 0),
        end: DateTime.utc(2026, 11, 26, 6, 30),
        prayerDay: today,
        islamicMidnight: null,
        city: city,
      );

      // Before first launch is completed, syncing should NOT auto-create Qada
      await state.syncWithLiveStatus(
        [fajrWindow],
        {fajrWindow: PrayerStatus.past},
      );
      expect(state.totalPendingQada, 0);

      // Mark first launch completed
      await state.setFirstLaunchCompleted(startedAt: today);

      // Now sync past prayer
      await state.syncWithLiveStatus(
        [fajrWindow],
        {fajrWindow: PrayerStatus.past},
      );
      expect(state.totalPendingQada, 1);
      expect(state.qadaList.single.prayer, 'Fajr');

      // Sync again with same window - should not create duplicate
      await state.syncWithLiveStatus(
        [fajrWindow],
        {fajrWindow: PrayerStatus.past},
      );
      expect(state.totalPendingQada, 1);
    });

    test(
      'syncWithLiveStatus catches up missed prayers across days away',
      () async {
        final city = starterCities.first;
        final calculationMethod = calculationMethods[1];
        final madhab = Madhab.shafi;
        final startedAt = DateTime.utc(2026, 11, 26);
        final now = DateTime.utc(2026, 12, 6, 23, 59);

        await state.setFirstLaunchCompleted(startedAt: startedAt);
        final reopenedState = PrayerTrackerState.forTesting(database);
        await reopenedState.initialize();
        await reopenedState.syncWithLiveStatus(
          const [],
          const {},
          city: city,
          calculationMethod: calculationMethod,
          madhab: madhab,
          now: now,
        );

        final firstPrayerDay = city.localDateAt(startedAt);
        final currentPrayerDay = city.localDateAt(now);
        final expectedMissed =
            buildPrayerWindowsForRange(
              city: city,
              startPrayerDay: firstPrayerDay,
              days: currentPrayerDay.difference(firstPrayerDay).inDays + 1,
              calculationMethod: calculationMethod,
              madhab: madhab,
            ).where((window) {
              return window.end.isAfter(startedAt) && !window.end.isAfter(now);
            }).toList();

        expect(reopenedState.totalPendingQada, expectedMissed.length);
        expect(
          reopenedState.qadaList.map((item) => item.date).toSet().length,
          greaterThanOrEqualTo(10),
        );

        await reopenedState.syncWithLiveStatus(
          const [],
          const {},
          city: city,
          calculationMethod: calculationMethod,
          madhab: madhab,
          now: now,
        );
        expect(reopenedState.totalPendingQada, expectedMissed.length);
      },
    );

    test('sync catches Isha when the app stays open across Fajr', () async {
      tzdata.initializeTimeZones();
      final city = starterCities.firstWhere((item) => item.name == 'Dhaka');
      final calculationMethod = city.automaticProfile.method;
      final madhab = city.automaticProfile.madhab;
      final yesterday = DateTime.utc(2026, 12, 12);
      final windows = buildPrayerWindowsForRange(
        city: city,
        startPrayerDay: yesterday,
        days: 2,
        calculationMethod: calculationMethod,
        madhab: madhab,
      );
      final isha = windows.firstWhere(
        (window) => window.prayer == 'Isha' && window.prayerDay == yesterday,
      );
      final beforeFajr = isha.end.subtract(const Duration(minutes: 1));
      final afterFajr = isha.end.add(const Duration(minutes: 1));
      expect(city.localDateAt(beforeFajr), city.localDateAt(afterFajr));

      List<PrayerWindow> windowsFor(DateTime now, DateTime prayerDay) =>
          windows.where((window) => window.prayerDay == prayerDay).toList();

      Map<PrayerWindow, PrayerStatus> statusesFor(
        Iterable<PrayerWindow> dayWindows,
        DateTime now,
      ) => {
        for (final window in dayWindows)
          window: now.isBefore(window.start)
              ? PrayerStatus.upcoming
              : !now.isBefore(window.end)
              ? PrayerStatus.past
              : PrayerStatus.current,
      };

      await state.setFirstLaunchCompleted(
        startedAt: DateTime.utc(2026, 12, 10),
      );

      final beforeFajrWindows = windowsFor(beforeFajr, isha.prayerDay);
      await state.syncWithLiveStatus(
        beforeFajrWindows,
        statusesFor(beforeFajrWindows, beforeFajr),
        city: city,
        calculationMethod: calculationMethod,
        madhab: madhab,
        now: beforeFajr,
      );
      expect(
        state.qadaList.any(
          (item) => item.prayer == 'Isha' && item.date == '2026-12-12',
        ),
        isFalse,
      );

      final currentPrayerDay = city.localDateAt(afterFajr);
      final afterFajrWindows = windowsFor(afterFajr, currentPrayerDay);
      await state.syncWithLiveStatus(
        afterFajrWindows,
        statusesFor(afterFajrWindows, afterFajr),
        city: city,
        calculationMethod: calculationMethod,
        madhab: madhab,
        now: afterFajr,
      );

      expect(
        state.qadaList.any(
          (item) => item.prayer == 'Isha' && item.date == '2026-12-12',
        ),
        isTrue,
      );
    });

    test('clearing automatic Qada preserves missed history across syncs and reloads', () async {
      final city = starterCities.first;
      final prayerDay = DateTime.utc(2026, 11, 26);
      final fajrWindow = PrayerWindow(
        prayer: 'Fajr',
        start: DateTime.utc(2026, 11, 26, 5, 0),
        end: DateTime.utc(2026, 11, 26, 6, 30),
        prayerDay: prayerDay,
        islamicMidnight: null,
        city: city,
      );
      final statuses = {fajrWindow: PrayerStatus.past};

      await state.setFirstLaunchCompleted(startedAt: prayerDay);
      await state.syncWithLiveStatus([fajrWindow], statuses);
      expect(state.totalPendingQada, 1);

      await state.clearPendingQada();
      await state.syncWithLiveStatus([fajrWindow], statuses);
      expect(state.totalPendingQada, 0);
      expect(state.qadaList.single.isDismissed, isTrue);

      final reloadedState = PrayerTrackerState.forTesting(database);
      await reloadedState.initialize();
      await reloadedState.syncWithLiveStatus([fajrWindow], statuses);
      expect(reloadedState.totalPendingQada, 0);
      expect(reloadedState.qadaList.single.isDismissed, isTrue);
      expect((await database.getAllRecords()).single.dismissed, isTrue);
    });

    test(
      'recreates missed history from markers left by the old clear behavior',
      () async {
        final city = starterCities.first;
        final prayerDay = DateTime.utc(2026, 11, 26);
        final fajrWindow = PrayerWindow(
          prayer: 'Fajr',
          start: DateTime.utc(2026, 11, 26, 5),
          end: DateTime.utc(2026, 11, 26, 6, 30),
          prayerDay: prayerDay,
          islamicMidnight: null,
          city: city,
        );
        final statuses = {fajrWindow: PrayerStatus.past};

        await state.setFirstLaunchCompleted(startedAt: prayerDay);
        await state.syncWithLiveStatus([fajrWindow], statuses);
        final deletedRecordId = state.qadaList.single.recordId!;
        await state.clearPendingQada();
        await database.deleteRecord(deletedRecordId);

        final upgradedState = PrayerTrackerState.forTesting(database);
        await upgradedState.initialize();
        await upgradedState.syncWithLiveStatus([fajrWindow], statuses);

        expect(upgradedState.totalPendingQada, 0);
        expect(upgradedState.qadaList, hasLength(1));
        expect(upgradedState.qadaList.single.isDismissed, isTrue);
        expect((await database.getAllRecords()).single.dismissed, isTrue);
      },
    );

    test('markMissedPrayerDone marks as on-time and removes pending automatic Qada', () async {
      final city = starterCities.first;
      final today = DateTime.utc(2026, 11, 26);
      final dhuhrWindow = PrayerWindow(
        prayer: 'Dhuhr',
        start: DateTime.utc(2026, 11, 26, 12, 0),
        end: DateTime.utc(2026, 11, 26, 15, 0),
        prayerDay: today,
        islamicMidnight: null,
        city: city,
      );

      await state.setFirstLaunchCompleted(startedAt: today);
      await state.syncWithLiveStatus(
        [dhuhrWindow],
        {dhuhrWindow: PrayerStatus.past},
      );
      expect(state.totalPendingQada, 1);

      // User says: I prayed on time!
      await state.markMissedPrayerDone('Dhuhr', today);
      expect(state.isPrayerDone('Dhuhr', today), isTrue);
      expect(state.totalPendingQada, 0);

      final history = await state.completedHistory();
      expect(history.length, 1);
      expect(history.single.isQada, isFalse);
    });

    test('markMissedPrayerLate records made up Qada and does not claim on-time completion', () async {
      final city = starterCities.first;
      final today = DateTime.utc(2026, 11, 26);
      final asrWindow = PrayerWindow(
        prayer: 'Asr',
        start: DateTime.utc(2026, 11, 26, 15, 0),
        end: DateTime.utc(2026, 11, 26, 17, 0),
        prayerDay: today,
        islamicMidnight: null,
        city: city,
      );

      await state.setFirstLaunchCompleted(startedAt: today);
      await state.syncWithLiveStatus(
        [asrWindow],
        {asrWindow: PrayerStatus.past},
      );
      expect(state.totalPendingQada, 1);

      // User says: I prayed late (made up)
      await state.markMissedPrayerLate('Asr', today);
      expect(state.isPrayerDone('Asr', today), isTrue);
      expect(state.totalPendingQada, 0);

      final history = await state.completedHistory();
      expect(history.length, 1);
      expect(
        history.single.isQada,
        isTrue,
      ); // Correctly logged as Qada made up!
    });

    test('plan starting tomorrow defers home pills today and calculates exact pace', () async {
      // 14 Fajr over 7 days starting tomorrow -> exactly 2/day (not 14/8=2 with weird day count)
      // 8 Fajr over 7 days starting tomorrow -> ceil(8/7) = 2/day (whereas 8/8 would wrongly be 1/day!)
      await state.addManualQada('Fajr', count: 8);
      final now = DateTime.now();
      final todayDate = DateTime(now.year, now.month, now.day);
      final tomorrowDate = todayDate.add(const Duration(days: 1));
      final weekEndFromTomorrow = tomorrowDate.add(
        const Duration(days: 6),
      ); // 7 days total starting tomorrow

      await state.setTargetCompletionDate(
        weekEndFromTomorrow,
        startDate: tomorrowDate,
      );

      expect(state.isPlanScheduledForToday(), isFalse);
      expect(state.getScheduledQadaFor('Fajr'), isEmpty);
      expect(state.getDailyQuotaFor('Fajr'), 2);

      // Tomorrow, the plan becomes active with the exact 7-day pace (ceil(8/7) = 2)
      expect(state.isPlanScheduledForToday(tomorrowDate), isTrue);
      expect(state.getDailyQuotaFor('Fajr', nowOverride: tomorrowDate), 2);

      // Reloading from DB preserves startDate and targetDate
      final reloaded = PrayerTrackerState.forTesting(database);
      await reloaded.initialize();
      expect(reloaded.isPlanScheduledForToday(), isFalse);
      expect(reloaded.getDailyQuotaFor('Fajr'), 2);

      // Switching start to Today updates immediately (ceil(8 / 8) = 1/day)
      await reloaded.setTargetCompletionDate(
        weekEndFromTomorrow,
        startDate: todayDate,
      );
      expect(reloaded.isPlanScheduledForToday(), isTrue);
      expect(reloaded.getScheduledQadaFor('Fajr'), ['Fajr']);
      expect(reloaded.getDailyQuotaFor('Fajr'), 1);
    });

    test('isCurrentlyPastIsha detects evening after Isha vs daytime and early morning', () {
      tzdata.initializeTimeZones();
      final dhaka = starterCities.firstWhere((c) => c.name == 'Dhaka');
      final method = dhaka.automaticProfile.method;
      final madhab = dhaka.automaticProfile.madhab;

      // 14:00 local Dhaka (08:00 UTC) -> before Isha
      final afternoonDhaka = DateTime.utc(2026, 12, 3, 8, 0);
      expect(
        isCurrentlyPastIsha(
          city: dhaka,
          now: afternoonDhaka,
          calculationMethod: method,
          madhab: madhab,
        ),
        isFalse,
      );

      // 22:00 local Dhaka (16:00 UTC) -> after Isha adhan
      final nightDhaka = DateTime.utc(2026, 12, 3, 16, 0);
      expect(
        isCurrentlyPastIsha(
          city: dhaka,
          now: nightDhaka,
          calculationMethod: method,
          madhab: madhab,
        ),
        isTrue,
      );

      // 01:00 local Dhaka Dec 4 (19:00 UTC Dec 3) -> new local day before Fajr, should default to Today
      final earlyMorningDhaka = DateTime.utc(2026, 12, 3, 19, 0);
      expect(
        isCurrentlyPastIsha(
          city: dhaka,
          now: earlyMorningDhaka,
          calculationMethod: method,
          madhab: madhab,
        ),
        isFalse,
      );
    });

    test('GPS city persistence, nearest starter city fallback, and schedule building', () async {
      // Nearest starter city checks
      final nearDhaka = nearestStarterCity(23.75, 90.39);
      expect(nearDhaka.name, 'Dhaka');
      expect(nearDhaka.countryCode, 'BD');

      final nearLondon = nearestStarterCity(51.51, -0.10);
      expect(nearLondon.name, 'London');
      expect(nearLondon.countryCode, 'GB');

      // Save and restore GPS city from SQLite
      final gpsCity = PrayerCity(
        name: 'Chattogram',
        coordinates: Coordinates(22.3569, 91.7832),
        timeZone: 'Asia/Dhaka',
        countryCode: 'BD',
        isGps: true,
      );

      await state.saveGpsCity(gpsCity);
      final restored = await state.getSavedGpsCity();
      expect(restored, isNotNull);
      expect(restored!.name, 'Chattogram');
      expect(restored.isGps, isTrue);
      expect(restored.timeZone, 'Asia/Dhaka');
      expect(restored.countryCode, 'BD');
      expect(restored.coordinates.latitude, closeTo(22.3569, 0.0001));
      expect(restored.coordinates.longitude, closeTo(91.7832, 0.0001));

      // Schedule builds cleanly for GPS city
      final schedule = buildPrayerWindowSchedule(
        city: restored,
        now: DateTime.utc(2026, 12, 3, 12, 0),
        calculationMethod: restored.automaticProfile.method,
        madhab: restored.automaticProfile.madhab,
      );
      expect(schedule.windows, isNotEmpty);

      // Clearing GPS disables it on next load
      await state.clearGpsCity();
      expect(await state.getSavedGpsCity(), isNull);
    });

    test('onboarding cutoff prevents auto-logging earlier windows from the same day', () async {
      final city = starterCities.first;
      final today = DateTime.utc(2026, 12, 3);
      final fajrWindow = PrayerWindow(
        prayer: 'Fajr',
        start: DateTime.utc(2026, 12, 3, 5, 0),
        end: DateTime.utc(2026, 12, 3, 6, 30),
        prayerDay: today,
        islamicMidnight: null,
        city: city,
      );
      final maghribWindow = PrayerWindow(
        prayer: 'Maghrib',
        start: DateTime.utc(2026, 12, 3, 17, 0),
        end: DateTime.utc(2026, 12, 3, 18, 30),
        prayerDay: today,
        islamicMidnight: null,
        city: city,
      );

      // User completes onboarding at 17:30 UTC (after Fajr ended, before Maghrib ended).
      await state.setFirstLaunchCompleted(
        startedAt: DateTime.utc(2026, 12, 3, 17, 30),
      );
      await state.syncWithLiveStatus(
        [fajrWindow, maghribWindow],
        {fajrWindow: PrayerStatus.past, maghribWindow: PrayerStatus.current},
      );
      expect(state.totalPendingQada, 0);

      // Once Maghrib ends (18:35 UTC), Maghrib IS logged as Qada, Fajr is still skipped.
      await state.syncWithLiveStatus(
        [fajrWindow, maghribWindow],
        {fajrWindow: PrayerStatus.past, maghribWindow: PrayerStatus.past},
      );
      expect(state.totalPendingQada, 1);
      expect(state.qadaList.single.prayer, 'Maghrib');
    });

    test('completing plan Qada at 00:48 during yesterday Isha files under yesterday prayer day', () async {
      final city = starterCities.first;
      final yesterday = DateTime.utc(2026, 12, 2);
      final ishaWindow = PrayerWindow(
        prayer: 'Isha',
        start: DateTime.utc(2026, 12, 2, 19, 0),
        end: DateTime.utc(2026, 12, 3, 5, 0),
        prayerDay: yesterday,
        islamicMidnight: DateTime.utc(2026, 12, 3, 0, 0),
        city: city,
      );

      // Simulated clock at 00:48 on Dec 3 while Dec 2's Isha is still active
      final lateNightState = PrayerTrackerState.forTesting(
        database,
        clock: () => DateTime.utc(2026, 12, 3, 0, 48),
      );
      await lateNightState.initialize();
      await lateNightState.setFirstLaunchCompleted(
        startedAt: DateTime.utc(2026, 12, 1),
      );
      await lateNightState.addManualQada('Isha', count: 3);
      await lateNightState.syncWithLiveStatus(
        [ishaWindow],
        {ishaWindow: PrayerStatus.current},
      );
      await lateNightState.setTargetCompletionDate(
        DateTime(2026, 12, 10),
        startDate: DateTime(2026, 12, 3),
      );
      expect(lateNightState.currentPrayerDay, yesterday);
      expect(lateNightState.isPlanScheduledForToday(), isFalse);

      await lateNightState.completePlanQada('Isha', 'Isha', count: 1);
      expect(lateNightState.getTodayCompletedPlanQadaCount('Isha', 'Isha'), 1);
      expect(lateNightState.isPlanQadaDoneForToday('Isha', 'Isha'), isTrue);

      final completedRecord = (await database.getCompletedRecords()).single;
      expect(completedRecord.planDay, '2026-12-02');

      final reloadedState = PrayerTrackerState.forTesting(
        database,
        clock: () => DateTime.utc(2026, 12, 3, 19),
      );
      await reloadedState.initialize();
      final todayIshaWindow = PrayerWindow(
        prayer: 'Isha',
        start: DateTime.utc(2026, 12, 3, 19),
        end: DateTime.utc(2026, 12, 4, 5),
        prayerDay: DateTime.utc(2026, 12, 3),
        islamicMidnight: DateTime.utc(2026, 12, 4),
        city: city,
      );
      await reloadedState.syncWithLiveStatus(
        [todayIshaWindow],
        {todayIshaWindow: PrayerStatus.current},
      );

      expect(reloadedState.isPlanScheduledForToday(), isTrue);
      expect(reloadedState.getTodayCompletedPlanQadaCount('Isha', 'Isha'), 0);
      expect(reloadedState.isPlanQadaDoneForToday('Isha', 'Isha'), isFalse);
    });
  });
}
