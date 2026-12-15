import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';

import 'debug/debug_clock.dart';
import 'prayer/location_service.dart';
import 'prayer/prayer_schedule.dart';
import 'prayer/qada_state.dart';
import 'reminders/reminder_scheduler.dart';
import 'screens/history_screen.dart';
import 'screens/qada_screen.dart';
import 'screens/salah_screen.dart';
import 'screens/settings_screen.dart';

class SalahQadaApp extends StatefulWidget {
  const SalahQadaApp({super.key});

  @override
  State<SalahQadaApp> createState() => _SalahQadaAppState();
}

class _SalahQadaAppState extends State<SalahQadaApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final modeStr = await PrayerTrackerState.instance.getThemeMode();
    if (modeStr != null && mounted) {
      setState(() {
        if (modeStr == 'dark') _themeMode = ThemeMode.dark;
        if (modeStr == 'light') _themeMode = ThemeMode.light;
        if (modeStr == 'system') _themeMode = ThemeMode.system;
      });
    }
  }

  void _updateThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    final str = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
    unawaited(PrayerTrackerState.instance.setThemeMode(str));
  }

  @override
  Widget build(BuildContext context) {
    // "Pillars"-inspired soothing, minimal Islamic aesthetic:
    const primaryGreen = Color(0xFF1B4D3E);
    const surfaceCanvas = Color(0xFFF3EBDD);
    const lightSurface = Color(0xFFFCF8F0);

    // Dark mode palette: near-black charcoal with jade highlights.
    const darkPrimary = Color(0xFF70B596);
    const darkBackground = Color(0xFF080B09);
    const darkSurface = Color(0xFF101612);

    return MaterialApp(
      title: 'QadaPath',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryGreen,
          primary: primaryGreen,
          surface: surfaceCanvas,
          surfaceContainerLowest: const Color(0xFFFFFDF8),
          surfaceContainerLow: const Color(0xFFF6F0E5),
          surfaceContainer: const Color(0xFFEEE6D8),
          surfaceContainerHigh: const Color(0xFFE6DCCB),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: surfaceCanvas,
        cardTheme: CardThemeData(
          color: lightSurface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0x0F000000), width: 1),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: lightSurface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0x0F000000), width: 1),
          ),
          titleTextStyle: const TextStyle(
            color: Color(0xFF1A2E26),
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          contentTextStyle: const TextStyle(
            color: Color(0xFF5A6660),
            fontSize: 14,
            height: 1.4,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: primaryGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: primaryGreen,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            side: BorderSide(color: primaryGreen.withValues(alpha: 0.25)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: primaryGreen,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF6F0E5),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0x18000000)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0x18000000)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: primaryGreen, width: 1.5),
          ),
        ),
        datePickerTheme: DatePickerThemeData(
          backgroundColor: lightSurface,
          headerBackgroundColor: primaryGreen,
          headerForegroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: false,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.transparent,
          titleTextStyle: TextStyle(
            color: Color(0xFF1A2E26),
            fontSize: 25,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: lightSurface,
          elevation: 0,
          height: 68,
          indicatorColor: primaryGreen.withValues(alpha: 0.12),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: primaryGreen, size: 24);
            }
            return IconThemeData(color: Colors.grey.shade500, size: 24);
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primaryGreen,
              );
            }
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade500,
            );
          }),
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: darkPrimary,
          primary: darkPrimary,
          surface: darkBackground,
          surfaceContainerLowest: darkSurface,
          surfaceContainerLow: const Color(0xFF151D18),
          surfaceContainer: const Color(0xFF1A241E),
          surfaceContainerHigh: const Color(0xFF222D26),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: darkBackground,
        cardTheme: CardThemeData(
          color: darkSurface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0x22FFFFFF), width: 1),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: darkSurface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0x22FFFFFF), width: 1),
          ),
          titleTextStyle: const TextStyle(
            color: Color(0xFFE1E7E4),
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          contentTextStyle: const TextStyle(
            color: Color(0xFFB0B9B4),
            fontSize: 14,
            height: 1.4,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: darkPrimary,
            foregroundColor: const Color(0xFF121614),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: darkPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            side: BorderSide(color: darkPrimary.withValues(alpha: 0.35)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: darkPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF151D18),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0x22FFFFFF)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0x22FFFFFF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: darkPrimary, width: 1.5),
          ),
        ),
        datePickerTheme: DatePickerThemeData(
          backgroundColor: darkSurface,
          headerBackgroundColor: darkPrimary,
          headerForegroundColor: const Color(0xFF121614),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: false,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.transparent,
          titleTextStyle: TextStyle(
            color: Color(0xFFE1E7E4),
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: darkSurface,
          elevation: 0,
          height: 68,
          indicatorColor: darkPrimary.withValues(alpha: 0.16),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: darkPrimary, size: 24);
            }
            return IconThemeData(color: Colors.grey.shade500, size: 24);
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: darkPrimary,
              );
            }
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade500,
            );
          }),
        ),
        useMaterial3: true,
      ),
      home: AppShell(
        themeMode: _themeMode,
        onThemeModeChanged: _updateThemeMode,
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  PrayerCity _selectedCity = starterCities.first;
  PrayerSettingsMode _settingsMode = PrayerSettingsMode.automatic;
  PrayerCalculationMethod _manualCalculationMethod = calculationMethods[1];
  Madhab _manualMadhab = Madhab.shafi;

  PrayerCalculationProfile get _automaticProfile =>
      _selectedCity.automaticProfile;

  PrayerCalculationMethod get _selectedCalculationMethod =>
      _settingsMode == PrayerSettingsMode.automatic
      ? _automaticProfile.method
      : _manualCalculationMethod;

  Madhab get _selectedMadhab => _settingsMode == PrayerSettingsMode.automatic
      ? _automaticProfile.madhab
      : _manualMadhab;

  @override
  void initState() {
    super.initState();
    _loadLocalState();
  }

  Future<void> _loadLocalState() async {
    final tracker = PrayerTrackerState.instance;
    await tracker.initialize();
    final savedGpsCity = await tracker.getSavedGpsCity();
    final cityName = await tracker.getSelectedCity();
    final modeName = await tracker.getSettingsMode();
    final methodName = await tracker.getCalculationMethod();
    final madhabName = await tracker.getMadhab();
    if (!mounted) return;

    final matches = starterCities.where((item) => item.name == cityName);
    final manualCity = matches.isEmpty ? null : matches.first;
    final city = savedGpsCity ?? manualCity;
    final mode = PrayerSettingsMode.values
        .where((item) => item.name == modeName)
        .firstOrNull;
    final method = calculationMethods
        .where((item) => item.name == methodName)
        .firstOrNull;
    final madhab = Madhab.values
        .where((item) => item.name == madhabName)
        .firstOrNull;

    if (!mounted) return;
    setState(() {
      if (city != null) _selectedCity = city;
      if (mode != null) _settingsMode = mode;
      if (method != null) _manualCalculationMethod = method;
      if (madhab != null) _manualMadhab = madhab;
    });

    if (savedGpsCity != null) {
      unawaited(_refreshGpsSilently(savedGpsCity));
    }
    unawaited(_syncReminders());
  }

  Future<void> _syncReminders() async {
    final tracker = PrayerTrackerState.instance;
    await ReminderScheduler.instance.syncAll(
      city: _selectedCity,
      calculationMethod: _selectedCalculationMethod,
      madhab: _selectedMadhab,
      settings: tracker.reminderSettings,
      now: prayerClock(),
      isPrayerCompleted: tracker.isPrayerDone,
    );
  }

  Future<void> _refreshGpsSilently(PrayerCity previousGps) async {
    final result = await LocationService.detectCurrentCity(
      requestPermission: false,
    );
    final detected = result.city;
    if (detected == null ||
        result.confirmationAccuracyMeters != null ||
        !mounted) {
      return;
    }

    final movedKm = haversineDistanceKm(
      previousGps.coordinates.latitude,
      previousGps.coordinates.longitude,
      detected.coordinates.latitude,
      detected.coordinates.longitude,
    );
    if (movedKm > 5 ||
        detected.name != previousGps.name ||
        detected.timeZone != previousGps.timeZone) {
      await PrayerTrackerState.instance.saveGpsCity(detected);
      if (mounted && _selectedCity.isGps) {
        setState(() => _selectedCity = detected);
      }
    }
  }

  Future<void> _applyCityChange(PrayerCity city) async {
    setState(() => _selectedCity = city);
    if (city.isGps) {
      await PrayerTrackerState.instance.saveGpsCity(city);
    } else {
      await PrayerTrackerState.instance.clearGpsCity();
      await PrayerTrackerState.instance.setSelectedCity(city.name);
    }
    unawaited(_syncReminders());
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      PrayerHomeScreen(
        city: _selectedCity,
        calculationMethod: _selectedCalculationMethod,
        madhab: _selectedMadhab,
        onCityChanged: _applyCityChange,
      ),
      QadaScreen(
        city: _selectedCity,
        calculationMethod: _selectedCalculationMethod,
        madhab: _selectedMadhab,
      ),
      const HistoryScreen(),
      SettingsScreen(
        themeMode: widget.themeMode,
        onThemeModeChanged: widget.onThemeModeChanged,
        selectedCity: _selectedCity,
        settingsMode: _settingsMode,
        selectedCalculationMethod: _selectedCalculationMethod,
        selectedMadhab: _selectedMadhab,
        automaticProfile: _automaticProfile,
        onCityChanged: _applyCityChange,
        onSettingsModeChanged: (mode) {
          setState(() => _settingsMode = mode);
          unawaited(PrayerTrackerState.instance.setSettingsMode(mode.name));
          unawaited(_syncReminders());
        },
        onCalculationMethodChanged: (method) {
          setState(() {
            _manualCalculationMethod = method;
            _settingsMode = PrayerSettingsMode.manual;
          });
          unawaited(
            PrayerTrackerState.instance.setCalculationMethod(method.name),
          );
          unawaited(
            PrayerTrackerState.instance.setSettingsMode(
              PrayerSettingsMode.manual.name,
            ),
          );
          unawaited(_syncReminders());
        },
        onMadhabChanged: (madhab) {
          setState(() {
            _manualMadhab = madhab;
            _settingsMode = PrayerSettingsMode.manual;
          });
          unawaited(PrayerTrackerState.instance.setMadhab(madhab.name));
          unawaited(
            PrayerTrackerState.instance.setSettingsMode(
              PrayerSettingsMode.manual.name,
            ),
          );
          unawaited(_syncReminders());
        },
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule),
            label: 'Salah',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Qada',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
