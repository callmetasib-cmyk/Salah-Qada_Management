import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'prayer/location_service.dart';
import 'prayer/prayer_schedule.dart';
import 'prayer/prayer_tier.dart';
import 'prayer/qada_state.dart';
import 'reminders/reminder_planner.dart';
import 'reminders/reminder_scheduler.dart';
import 'reminders/reminder_strings.dart';
import 'widgets/salah_dial_visualizer.dart';

void main() {
  tzdata.initializeTimeZones();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Time zone boundary data'],
      'Time zone boundary data © OpenStreetMap contributors, available under the Open Database License (ODbL). '
      'Boundaries built by Timezone Boundary Builder '
      '(https://github.com/evansiroky/timezone-boundary-builder).\n'
      'Data license: https://opendatacommons.org/licenses/odbl/1-0/',
    );
  });
  runApp(const SalahQadaApp());
}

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
    const surfaceCanvas = Color(0xFFF9F9F6);

    // Dark mode palette: Deep charcoal/slate with rich jade highlights
    const darkPrimary = Color(0xFF5BA48A);
    const darkBackground = Color(0xFF121614);
    const darkSurface = Color(0xFF1C221F);

    return MaterialApp(
      title: 'QadaPath: Qada Manager',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryGreen,
          primary: primaryGreen,
          surface: surfaceCanvas,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFF3F5F2),
          surfaceContainer: const Color(0xFFECEFEA),
          surfaceContainerHigh: const Color(0xFFE5E9E2),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: surfaceCanvas,
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0x0F000000), width: 1),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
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
          fillColor: const Color(0xFFF3F5F2),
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
          backgroundColor: Colors.white,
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
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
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
          surfaceContainerLow: const Color(0xFF232B27),
          surfaceContainer: const Color(0xFF2A342F),
          surfaceContainerHigh: const Color(0xFF333E38),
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
          fillColor: const Color(0xFF242C28),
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
            fontSize: 20,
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
      now: _prayerClock(),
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

const _debugPrayerClockOverride = String.fromEnvironment('PRAYER_DEBUG_NOW');
DateTime? _debugClockBase;
DateTime? _debugClockRealStart;

DateTime _prayerClock() {
  if (!kReleaseMode && _debugPrayerClockOverride.isNotEmpty) {
    final override = _debugClockBase ??= DateTime.tryParse(
      _debugPrayerClockOverride,
    );
    if (override != null) {
      _debugClockRealStart ??= DateTime.now();
      final elapsed = DateTime.now().difference(_debugClockRealStart!);
      return override.add(elapsed);
    }
  }
  return DateTime.now();
}

class PrayerHomeScreen extends StatefulWidget {
  const PrayerHomeScreen({
    super.key,
    required this.city,
    required this.calculationMethod,
    required this.madhab,
    this.onCityChanged,
  });

  final PrayerCity city;
  final PrayerCalculationMethod calculationMethod;
  final Madhab madhab;
  final ValueChanged<PrayerCity>? onCityChanged;

  @override
  State<PrayerHomeScreen> createState() => _PrayerHomeScreenState();
}

class _PrayerHomeScreenState extends State<PrayerHomeScreen>
    with WidgetsBindingObserver {
  late PrayerLiveController _controller;
  late StreamSubscription<PrayerLiveState> _stateSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = PrayerLiveController(
      city: widget.city,
      calculationMethod: widget.calculationMethod,
      madhab: widget.madhab,
      clock: _prayerClock,
    );
    _stateSubscription = _controller.states.listen((liveState) {
      unawaited(
        PrayerTrackerState.instance.syncWithLiveStatus(
          liveState.displayWindows,
          liveState.statuses,
          city: liveState.schedule.city,
          calculationMethod: widget.calculationMethod,
          madhab: widget.madhab,
          now: liveState.now,
        ),
      );
    });
    unawaited(
      PrayerTrackerState.instance.syncWithLiveStatus(
        _controller.state.displayWindows,
        _controller.state.statuses,
        city: _controller.state.schedule.city,
        calculationMethod: widget.calculationMethod,
        madhab: widget.madhab,
        now: _controller.state.now,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstLaunch();
    });
  }

  Future<void> _checkFirstLaunch() async {
    final tracker = PrayerTrackerState.instance;
    await tracker.initialize();
    final isDone = await tracker.isFirstLaunchCompleted();
    if (isDone || !mounted) return;

    await _showFirstLaunchWizard();
  }

  Future<void> _showFirstLaunchWizard() async {
    final tracker = PrayerTrackerState.instance;
    var step = 0; // 0: Select City, 1: Check Today's Prayers
    var selectedCity = widget.city;
    var isDetectingGps = false;
    String? gpsNotice;
    var pastPrayers = <PrayerWindow>[];
    final checkedPrayers = <PrayerWindow, bool>{};

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setWizardState) {
          if (step == 0) {
            final theme = Theme.of(context);
            return AlertDialog(
              title: const Text('Welcome to Salah & Qada'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Where are you located? We will use this to calculate your local prayer times.',
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: isDetectingGps
                          ? null
                          : () async {
                              setWizardState(() {
                                isDetectingGps = true;
                                gpsNotice = null;
                              });
                              final result =
                                  await LocationService.detectCurrentCity();
                              if (!dialogContext.mounted) return;
                              final detected = result.city;
                              var useDetected = detected != null;
                              final confirmationAccuracy =
                                  result.confirmationAccuracyMeters;
                              if (detected != null &&
                                  confirmationAccuracy != null) {
                                useDetected =
                                    await _confirmApproximateGpsLocation(
                                      dialogContext,
                                      detected,
                                      confirmationAccuracy,
                                    );
                              }
                              if (!dialogContext.mounted) return;
                              setWizardState(() {
                                isDetectingGps = false;
                                if (detected != null && useDetected) {
                                  selectedCity = detected;
                                  gpsNotice = confirmationAccuracy == null
                                      ? 'Detected: ${detected.name} (${detected.countryCode}), ${detected.timeZone}'
                                      : 'Approximate location confirmed: ${detected.name} (${detected.countryCode}), ${detected.timeZone}';
                                } else if (detected != null) {
                                  gpsNotice = 'Approximate location was not applied. Choose a city manually.';
                                } else {
                                  gpsNotice = _locationErrorMessage(
                                    result.failure,
                                  );
                                }
                              });
                            },
                      icon: isDetectingGps
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 18),
                      label: Text(
                        isDetectingGps
                            ? 'Detecting location...'
                            : 'Use my current location (GPS)',
                      ),
                    ),
                  ),
                  if (gpsNotice != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      gpsNotice!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selectedCity.isGps
                            ? theme.colorScheme.primary
                            : theme.colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  DropdownButtonFormField<PrayerCity>(
                    key: ValueKey(
                      selectedCity.isGps ? 'gps' : selectedCity.name,
                    ),
                    initialValue: selectedCity.isGps ? null : selectedCity,
                    hint: selectedCity.isGps
                        ? Text('${selectedCity.name} (GPS)')
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Or choose a city manually',
                      border: OutlineInputBorder(),
                    ),
                    items: starterCities.map((city) {
                      return DropdownMenuItem(
                        value: city,
                        child: Text('${city.name} (${city.countryCode})'),
                      );
                    }).toList(),
                    onChanged: (newCity) {
                      if (newCity != null) {
                        setWizardState(() {
                          selectedCity = newCity;
                          gpsNotice = null;
                        });
                      }
                    },
                  ),
                ],
              ),
              actions: [
                FilledButton(
                  onPressed: () async {
                    // Apply selected city
                    widget.onCityChanged?.call(selectedCity);
                    _controller.city = selectedCity;
                    if (selectedCity.isGps) {
                      await tracker.saveGpsCity(selectedCity);
                    } else {
                      await tracker.clearGpsCity();
                      await tracker.setSelectedCity(selectedCity.name);
                    }

                    // Recompute schedule for the selected city
                    final windows = _controller.state.displayWindows;
                    final statuses = _controller.state.statuses;

                    pastPrayers = windows
                        .where((w) => statuses[w] == PrayerStatus.past)
                        .toList();

                    for (final p in pastPrayers) {
                      checkedPrayers[p] = false;
                    }

                    if (pastPrayers.isEmpty) {
                      // No past prayers yet today in this city (e.g. early morning)
                      await tracker.setFirstLaunchCompleted();
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                      await tracker.syncWithLiveStatus(
                        windows,
                        statuses,
                        city: selectedCity,
                        calculationMethod: widget.calculationMethod,
                        madhab: widget.madhab,
                        now: _prayerClock(),
                      );
                      await _promptAndSyncRemindersAfterOnboarding();
                    } else {
                      // Move to Step 2
                      setWizardState(() {
                        step = 1;
                      });
                    }
                  },
                  child: const Text('Next →'),
                ),
              ],
            );
          }

          // Step 1: Today's checkoff
          return AlertDialog(
            title: Text('Today in ${selectedCity.name}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Which of today\'s earlier prayers did you already complete?',
                ),
                const SizedBox(height: 16),
                ...pastPrayers.map((prayer) {
                  return CheckboxListTile(
                    value: checkedPrayers[prayer] ?? false,
                    title: Text(prayer.prayer),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) {
                      setWizardState(() {
                        checkedPrayers[prayer] = val ?? false;
                      });
                    },
                  );
                }),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setWizardState(() {
                    step = 0;
                  });
                },
                child: const Text('Back'),
              ),
              FilledButton(
                onPressed: () async {
                  for (final entry in checkedPrayers.entries) {
                    if (entry.value) {
                      await tracker.markMissedPrayerDone(
                        entry.key.prayer,
                        entry.key.prayerDay,
                      );
                    }
                  }
                  await tracker.setFirstLaunchCompleted();
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                  }
                  await tracker.syncWithLiveStatus(
                    _controller.state.displayWindows,
                    _controller.state.statuses,
                    city: _controller.state.schedule.city,
                    calculationMethod: widget.calculationMethod,
                    madhab: widget.madhab,
                    now: _controller.state.now,
                  );
                  await _promptAndSyncRemindersAfterOnboarding();
                },
                child: const Text('Get Started'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _promptAndSyncRemindersAfterOnboarding() async {
    if (!mounted) return;
    final tracker = PrayerTrackerState.instance;
    final allow = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Prayer reminders'),
        content: const Text(ReminderStrings.permissionExplanation),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Enable'),
          ),
        ],
      ),
    );
    if (allow == true) {
      await ReminderScheduler.instance.requestPermissionsAfterOnboarding();
      await ReminderScheduler.instance.syncAll(
        city: _controller.city,
        calculationMethod: widget.calculationMethod,
        madhab: widget.madhab,
        settings: tracker.reminderSettings,
        now: _prayerClock(),
        isPrayerCompleted: tracker.isPrayerDone,
      );
    }
  }

  @override
  void didUpdateWidget(covariant PrayerHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city != widget.city) {
      _controller.city = widget.city;
    }
    if (oldWidget.calculationMethod != widget.calculationMethod) {
      _controller.calculationMethod = widget.calculationMethod;
    }
    if (oldWidget.madhab != widget.madhab) {
      _controller.madhab = widget.madhab;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.onAppResumed();
      unawaited(
        ReminderScheduler.instance.syncAll(
          city: widget.city,
          calculationMethod: widget.calculationMethod,
          madhab: widget.madhab,
          settings: PrayerTrackerState.instance.reminderSettings,
          now: _prayerClock(),
          isPrayerCompleted: PrayerTrackerState.instance.isPrayerDone,
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stateSubscription.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: PrayerTrackerState.instance,
      builder: (context, _) {
        return StreamBuilder<PrayerLiveState>(
          stream: _controller.states,
          initialData: _controller.state,
          builder: (context, snapshot) {
            final liveState = snapshot.data!;
            final current = liveState.currentWindow;
            final theme = Theme.of(context);

            return Scaffold(
              appBar: AppBar(
                title: const Text('Salah & Qada'),
                backgroundColor: Colors.transparent,
              ),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    Text(
                      'Assalamu alaikum',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Stay mindful of each salah and keep your qada journey organized.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SalahDialVisualizer(
                      currentWindow: current,
                      nextWindow: liveState.nextWindow,
                      currentTier: current == null
                          ? null
                          : liveState.tiers[current],
                      timeRemaining: liveState.timeRemaining,
                      now: liveState.now,
                      isDone:
                          current != null &&
                          PrayerTrackerState.instance.isPrayerDone(
                            current.prayer,
                            current.prayerDay,
                          ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: theme.cardTheme.color,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: theme.brightness == Brightness.dark
                              ? const Color(0x22FFFFFF)
                              : const Color(0x0F000000),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            widget.city.isGps
                                ? Icons.my_location_rounded
                                : Icons.location_on_outlined,
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${widget.city.name}${widget.city.isGps ? ' (GPS)' : ''} · '
                              '${widget.calculationMethod.name} · '
                              '${widget.madhab == Madhab.hanafi ? 'Hanafi' : 'Standard'}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Today\'s prayers',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...liveState.displayWindows.map((prayer) {
                      final isDone = PrayerTrackerState.instance.isPrayerDone(
                        prayer.prayer,
                        prayer.prayerDay,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _PrayerCard(
                          prayer: prayer,
                          localTimes: liveState.localTimes[prayer]!,
                          status: liveState.statuses[prayer]!,
                          tier: liveState.tiers[prayer],
                          isDone: isDone,
                          onToggleDone: () async {
                            final tracker = PrayerTrackerState.instance;
                            await tracker.togglePrayer(
                              prayer.prayer,
                              prayer.prayerDay,
                              liveState.statuses[prayer],
                            );
                            if (tracker.isPrayerDone(
                              prayer.prayer,
                              prayer.prayerDay,
                            )) {
                              await ReminderScheduler.instance.cancelForPrayer(
                                prayer.prayer,
                                prayer.prayerDay,
                              );
                            } else {
                              await ReminderScheduler.instance.syncAll(
                                city: widget.city,
                                calculationMethod: widget.calculationMethod,
                                madhab: widget.madhab,
                                settings: tracker.reminderSettings,
                                now: _prayerClock(),
                                isPrayerCompleted: tracker.isPrayerDone,
                              );
                            }
                          },
                          onConfirmMissedOnTime: () async {
                            await PrayerTrackerState.instance
                                .markMissedPrayerDone(
                                  prayer.prayer,
                                  prayer.prayerDay,
                                );
                            await ReminderScheduler.instance.cancelForPrayer(
                              prayer.prayer,
                              prayer.prayerDay,
                            );
                          },
                          onConfirmMissedLate: () async {
                            await PrayerTrackerState.instance
                                .markMissedPrayerLate(
                                  prayer.prayer,
                                  prayer.prayerDay,
                                );
                            await ReminderScheduler.instance.cancelForPrayer(
                              prayer.prayer,
                              prayer.prayerDay,
                            );
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.selectedCity,
    required this.settingsMode,
    required this.selectedCalculationMethod,
    required this.selectedMadhab,
    required this.automaticProfile,
    required this.onCityChanged,
    required this.onSettingsModeChanged,
    required this.onCalculationMethodChanged,
    required this.onMadhabChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final PrayerCity selectedCity;
  final PrayerSettingsMode settingsMode;
  final PrayerCalculationMethod selectedCalculationMethod;
  final Madhab selectedMadhab;
  final PrayerCalculationProfile automaticProfile;
  final ValueChanged<PrayerCity> onCityChanged;
  final ValueChanged<PrayerSettingsMode> onSettingsModeChanged;
  final ValueChanged<PrayerCalculationMethod> onCalculationMethodChanged;
  final ValueChanged<Madhab> onMadhabChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          // Theme Section
          Text(
            'Appearance',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardTheme.color,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: theme.brightness == Brightness.dark
                    ? const Color(0x22FFFFFF)
                    : const Color(0x0F000000),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  themeMode == ThemeMode.dark
                      ? Icons.dark_mode_outlined
                      : (themeMode == ThemeMode.light
                            ? Icons.light_mode_outlined
                            : Icons.brightness_auto_outlined),
                  color: theme.colorScheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Theme Mode',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
                SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Light', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Dark', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Auto', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (val) => onThemeModeChanged(val.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          Text(
            'Prayer calculations',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Choose a location and decide whether prayer times use regional recommendations or custom overrides.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          _CitySelector(
            selectedCity: selectedCity,
            onCityChanged: onCityChanged,
          ),
          const SizedBox(height: 12),
          _CalculationSelector(
            selectedCity: selectedCity,
            settingsMode: settingsMode,
            selectedCalculationMethod: selectedCalculationMethod,
            selectedMadhab: selectedMadhab,
            automaticProfile: automaticProfile,
            onSettingsModeChanged: onSettingsModeChanged,
            onCalculationMethodChanged: onCalculationMethodChanged,
            onMadhabChanged: onMadhabChanged,
          ),
          const SizedBox(height: 24),
          _RemindersSection(
            selectedCity: selectedCity,
            calculationMethod: selectedCalculationMethod,
            madhab: selectedMadhab,
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Open-source licenses'),
            subtitle: const Text('Third-party software and timezone data'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Salah & Qada',
            ),
          ),
        ],
      ),
    );
  }
}

class _CitySelector extends StatefulWidget {
  const _CitySelector({
    required this.selectedCity,
    required this.onCityChanged,
  });

  final PrayerCity selectedCity;
  final ValueChanged<PrayerCity> onCityChanged;

  @override
  State<_CitySelector> createState() => _CitySelectorState();
}

class _CitySelectorState extends State<_CitySelector> {
  bool _isDetecting = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedCity = widget.selectedCity;

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(
          selectedCity.isGps
              ? Icons.my_location_rounded
              : Icons.location_city_outlined,
          color: selectedCity.isGps ? theme.colorScheme.primary : null,
        ),
        title: const Text(
          'City / Location',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          selectedCity.isGps ? '${selectedCity.name} (GPS)' : selectedCity.name,
        ),
        children: [
          ListTile(
            dense: true,
            leading: Icon(
              Icons.my_location_rounded,
              color: theme.colorScheme.primary,
              size: 20,
            ),
            title: Text(
              selectedCity.isGps
                  ? 'Refresh current GPS location'
                  : 'Use current location (GPS)',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
            subtitle: Text(
              selectedCity.isGps
                  ? 'Active: ${selectedCity.name} (${selectedCity.coordinates.latitude.toStringAsFixed(2)}, ${selectedCity.coordinates.longitude.toStringAsFixed(2)})'
                  : 'Automatically detect an approximate location',
              style: const TextStyle(fontSize: 11),
            ),
            trailing: _isDetecting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    selectedCity.isGps
                        ? Icons.refresh_rounded
                        : Icons.gps_fixed_rounded,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
            onTap: _isDetecting ? null : () => _detectAndApplyGps(context),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: starterCities.length,
            separatorBuilder: (context, index) =>
                const Divider(height: 1, indent: 16, endIndent: 16),
            itemBuilder: (context, index) {
              final city = starterCities[index];
              final isSelected =
                  !selectedCity.isGps && city.name == selectedCity.name;
              return ListTile(
                dense: true,
                title: Text(
                  city.name,
                  style: TextStyle(
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: isSelected ? theme.colorScheme.primary : null,
                  ),
                ),
                subtitle: Text(
                  city.timeZone,
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: isSelected
                    ? Icon(
                        Icons.check_circle,
                        color: theme.colorScheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: isSelected
                    ? null
                    : () => _confirmCitySwitch(context, city),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _detectAndApplyGps(BuildContext context) async {
    setState(() => _isDetecting = true);
    final result = await LocationService.detectCurrentCity();
    if (!mounted || !context.mounted) return;
    setState(() => _isDetecting = false);

    final detected = result.city;
    if (detected != null) {
      final confirmationAccuracy = result.confirmationAccuracyMeters;
      if (confirmationAccuracy != null) {
        final confirmed = await _confirmApproximateGpsLocation(
          context,
          detected,
          confirmationAccuracy,
        );
        if (!mounted || !context.mounted || !confirmed) return;
      }

      widget.onCityChanged(detected);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location updated to ${detected.name} (GPS)'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (!context.mounted) return;
    final failure = result.failure;
    final needsSettings =
        failure == LocationFailureReason.servicesDisabled ||
        failure == LocationFailureReason.permissionDeniedForever;

    if (needsSettings) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Location Access Needed'),
          content: Text(_locationErrorMessage(failure)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                if (failure == LocationFailureReason.servicesDisabled) {
                  await LocationService.openLocationSettings();
                } else {
                  await LocationService.openAppSettings();
                }
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_locationErrorMessage(failure)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmCitySwitch(
    BuildContext context,
    PrayerCity newCity,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Switch city to ${newCity.name}?'),
        content: Text(
          'Changing your location will recalculate today\'s schedule for '
          '${newCity.name} (${newCity.timeZone}).\n\n'
          'Any earlier prayers that have already passed today in ${newCity.name} '
          'will be tracked based on your new local time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Switch city'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      widget.onCityChanged(newCity);
    }
  }
}

class _RemindersSection extends StatefulWidget {
  const _RemindersSection({
    required this.selectedCity,
    required this.calculationMethod,
    required this.madhab,
  });

  final PrayerCity selectedCity;
  final PrayerCalculationMethod calculationMethod;
  final Madhab madhab;

  @override
  State<_RemindersSection> createState() => _RemindersSectionState();
}

class _RemindersSectionState extends State<_RemindersSection> {
  Future<void> _updateAndSync(ReminderSettings next) async {
    final tracker = PrayerTrackerState.instance;
    await tracker.updateReminderSettings(next);
    await ReminderScheduler.instance.syncAll(
      city: widget.selectedCity,
      calculationMethod: widget.calculationMethod,
      madhab: widget.madhab,
      settings: next,
      now: _prayerClock(),
      isPrayerCompleted: tracker.isPrayerDone,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scheduler = ReminderScheduler.instance;

    return ListenableBuilder(
      listenable: PrayerTrackerState.instance,
      builder: (context, _) {
        final settings = PrayerTrackerState.instance.reminderSettings;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reminders',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Calm local alerts when prayer windows open or are about to end.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (!scheduler.notificationsEnabled) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFB77900).withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFB77900).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.notifications_off_outlined,
                      color: isDark ? const Color(0xFFE5A93C) : const Color(0xFFB77900),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        ReminderStrings.permissionDeniedBanner,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    TextButton(
                      onPressed: () => LocationService.openAppSettings(),
                      child: const Text('Settings'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ] else if (!scheduler.exactAlarmsAllowed && settings.masterEnabled) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.schedule_outlined, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ReminderStrings.inexactAlarmNote,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await scheduler.requestExactAlarmPermission();
                        await _updateAndSync(settings);
                      },
                      child: const Text('Allow'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Card(
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_none_rounded),
                    title: const Text(
                      'Prayer reminders',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('Schedule 7 days ahead on this device'),
                    value: settings.masterEnabled,
                    onChanged: (val) async {
                      if (val && !scheduler.notificationsEnabled) {
                        await scheduler.requestPermissionsAfterOnboarding();
                      }
                      await _updateAndSync(
                        settings.copyWith(masterEnabled: val),
                      );
                    },
                  ),
                  if (settings.masterEnabled) ...[
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      dense: true,
                      title: const Text('Window opened'),
                      subtitle: const Text('When a prayer time begins'),
                      value: settings.windowOpenedEnabled,
                      onChanged: (val) => _updateAndSync(
                        settings.copyWith(windowOpenedEnabled: val),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      dense: true,
                      title: const Text('Ending soon'),
                      subtitle: const Text('Before a prayer window closes'),
                      value: settings.endingSoonEnabled,
                      onChanged: (val) => _updateAndSync(
                        settings.copyWith(endingSoonEnabled: val),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Active prayers',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: reminderPrayerOrder.map((prayer) {
                              final enabled = settings.isPrayerEnabled(prayer);
                              return FilterChip(
                                label: Text(prayer),
                                selected: enabled,
                                onSelected: (val) {
                                  final updated = Map<String, bool>.from(
                                    settings.perPrayerEnabled,
                                  );
                                  updated[prayer] = val;
                                  _updateAndSync(
                                    settings.copyWith(
                                      perPrayerEnabled: updated,
                                    ),
                                  );
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.battery_saver_outlined, size: 20),
                    title: const Text(ReminderStrings.batteryHelpTitle),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                    onTap: () => _showBatteryHelpDialog(context),
                  ),
                  if (!kReleaseMode) ...[
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.science_outlined, size: 20),
                      title: const Text('Schedule demo (1m / 2m)'),
                      onTap: () async {
                        await scheduler.scheduleDemo();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Demo reminders scheduled for +1 min and +2 min.',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.list_alt_outlined, size: 20),
                      title: const Text('List pending reminders'),
                      onTap: () => _showPendingDialog(context),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showBatteryHelpDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(ReminderStrings.batteryHelpTitle),
        content: const Text(ReminderStrings.batteryHelpBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await LocationService.openAppSettings();
            },
            child: const Text('Open App Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _showPendingDialog(BuildContext context) async {
    final pending = await ReminderScheduler.instance.pendingReminders();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Pending reminders (${pending.length})'),
        content: SizedBox(
          width: double.maxFinite,
          child: pending.isEmpty
              ? const Text('No pending reminders scheduled.')
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: pending.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, index) {
                    final item = pending[index];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${item.title ?? ''} (#${item.id})'),
                      subtitle: Text(item.body ?? ''),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

String _locationErrorMessage(LocationFailureReason? reason) => switch (reason) {
  LocationFailureReason.servicesDisabled => 'Location services are turned off. Please enable GPS in your device settings.',
  LocationFailureReason.permissionDenied => 'Location permission was denied. You can choose a city manually or try again.',
  LocationFailureReason.permissionDeniedForever => 'Location permission is permanently denied. Please enable it in app settings.',
  LocationFailureReason.timeZoneUnavailable => 'Could not determine the time zone for this location. Please choose a city manually.',
  LocationFailureReason.unavailable || null => 'Could not determine your GPS location right now. Please try again or pick a city.',
};

Future<bool> _confirmApproximateGpsLocation(
  BuildContext context,
  PrayerCity city,
  double accuracyMeters,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm approximate location'),
          content: Text(
            'Android reports this location is accurate to about '
            '${accuracyMeters.round()} m. The detected area is '
            '${city.name} (${city.countryCode}), time zone ${city.timeZone}. '
            'Prayer times will use these coordinates and time zone. '
            'Use this only if the area and time zone look right; otherwise '
            'choose a city manually.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Choose manually'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Use this location'),
            ),
          ],
        ),
      ) ??
      false;
}

class _CalculationSelector extends StatelessWidget {
  const _CalculationSelector({
    required this.selectedCity,
    required this.settingsMode,
    required this.selectedCalculationMethod,
    required this.selectedMadhab,
    required this.automaticProfile,
    required this.onSettingsModeChanged,
    required this.onCalculationMethodChanged,
    required this.onMadhabChanged,
  });

  final PrayerCity selectedCity;
  final PrayerSettingsMode settingsMode;
  final PrayerCalculationMethod selectedCalculationMethod;
  final Madhab selectedMadhab;
  final PrayerCalculationProfile automaticProfile;
  final ValueChanged<PrayerSettingsMode> onSettingsModeChanged;
  final ValueChanged<PrayerCalculationMethod> onCalculationMethodChanged;
  final ValueChanged<Madhab> onMadhabChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.tune_outlined),
            title: const Text(
              'Calculation mode',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              settingsMode == PrayerSettingsMode.automatic
                  ? 'Automatic for ${selectedCity.name}'
                  : 'Manual override',
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<PrayerSettingsMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: PrayerSettingsMode.automatic,
                      label: Text('Automatic', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: PrayerSettingsMode.manual,
                      label: Text('Manual', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  selected: {settingsMode},
                  onSelectionChanged: (selection) =>
                      onSettingsModeChanged(selection.first),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  settingsMode == PrayerSettingsMode.automatic
                      ? 'Suggested for ${selectedCity.name}: '
                            '${automaticProfile.method.name}, '
                            '${_madhabLabel(automaticProfile.madhab)} Asr.'
                      : 'Select a calculation method and Asr juristic school below.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.calculate_outlined),
            title: const Text(
              'Calculation method',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(selectedCalculationMethod.name),
            children: [
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: calculationMethods.length,
                separatorBuilder: (context, index) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final method = calculationMethods[index];
                  final isSelected =
                      method.name == selectedCalculationMethod.name;
                  return ListTile(
                    dense: true,
                    title: Text(
                      method.name,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20,
                          )
                        : null,
                    onTap: () => onCalculationMethodChanged(method),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text(
              'Asr juristic method',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(_madhabLabel(selectedMadhab)),
            children: [
              ListTile(
                dense: true,
                title: Text(
                  'Standard (Shafi, Maliki, Hanbali)',
                  style: TextStyle(
                    fontWeight: selectedMadhab == Madhab.shafi
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: selectedMadhab == Madhab.shafi
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                ),
                trailing: selectedMadhab == Madhab.shafi
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: () => onMadhabChanged(Madhab.shafi),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                dense: true,
                title: Text(
                  'Hanafi',
                  style: TextStyle(
                    fontWeight: selectedMadhab == Madhab.hanafi
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: selectedMadhab == Madhab.hanafi
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                ),
                trailing: selectedMadhab == Madhab.hanafi
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: () => onMadhabChanged(Madhab.hanafi),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class QadaScreen extends StatefulWidget {
  const QadaScreen({super.key, this.city, this.calculationMethod, this.madhab});

  final PrayerCity? city;
  final PrayerCalculationMethod? calculationMethod;
  final Madhab? madhab;

  @override
  State<QadaScreen> createState() => _QadaScreenState();
}

class _QadaScreenState extends State<QadaScreen> {
  Timer? _dateRefreshTimer;

  @override
  void initState() {
    super.initState();
    _scheduleDateRefresh();
  }

  void _scheduleDateRefresh() {
    final now = _prayerClock().toLocal();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _dateRefreshTimer = Timer(nextDay.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _scheduleDateRefresh();
    });
  }

  @override
  void dispose() {
    _dateRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: PrayerTrackerState.instance,
      builder: (context, _) {
        final tracker = PrayerTrackerState.instance;
        final pending = tracker.qadaList
            .where((item) => !item.isMadeUp)
            .toList();
        final grouped = {
          for (final prayer in const [
            'Fajr',
            'Dhuhr',
            'Asr',
            'Maghrib',
            'Isha',
          ])
            prayer: pending.where((item) => item.prayer == prayer).toList(),
        };

        return Scaffold(
          appBar: AppBar(
            title: const Text('Qada tracker'),
            backgroundColor: Colors.transparent,
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showCreateQadaDialog(context, tracker),
            icon: const Icon(Icons.add),
            label: const Text('Add Qada'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
            children: [
              Card(
                elevation: 0,
                color: const Color(0xFF176B58)
                    .withValues(alpha: isDark ? 0.18 : 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: const Color(0xFF176B58)
                        .withValues(alpha: isDark ? 0.35 : 0.2),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: isDark
                            ? const Color(0xFF5BA48A)
                            : const Color(0xFF176B58),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          pending.isEmpty
                              ? 'No uncompleted prayers logged as Qada.'
                              : 'You have ${pending.length} uncompleted prayer(s) recorded.',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFFE1E7E4) : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (pending.isNotEmpty) ...[
                Card(
                  elevation: 0,
                  color: const Color(0xFFB77900)
                      .withValues(alpha: isDark ? 0.16 : 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: const Color(0xFFB77900)
                          .withValues(alpha: isDark ? 0.4 : 0.3),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.track_changes,
                              color: isDark
                                  ? const Color(0xFFE5A93C)
                                  : const Color(0xFFB77900),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Pace & Schedule Plan',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: isDark
                                    ? const Color(0xFFE5A93C)
                                    : const Color(0xFFB77900),
                              ),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () {
                                final isAfterIsha =
                                    widget.city != null &&
                                    widget.calculationMethod != null &&
                                    widget.madhab != null &&
                                    isCurrentlyPastIsha(
                                      city: widget.city!,
                                      now: _prayerClock(),
                                      calculationMethod:
                                          widget.calculationMethod!,
                                      madhab: widget.madhab!,
                                    );
                                _showPlanSetupDialog(
                                  context,
                                  tracker,
                                  isAfterIsha: isAfterIsha,
                                );
                              },
                              icon: const Icon(Icons.tune, size: 16),
                              label: Text(
                                tracker.targetCompletionDate == null
                                    ? 'Set Target'
                                    : 'Edit Plan',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (tracker.targetCompletionDate == null)
                          Text(
                            'Stack 1 Qada with each current prayer or set a target completion timeframe.',
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          )
                        else ...[
                          Builder(
                            builder: (context) {
                              final prayerDay = tracker.currentPrayerDay;
                              final nowDate = DateTime(
                                prayerDay.year,
                                prayerDay.month,
                                prayerDay.day,
                              );
                              final startsFuture =
                                  !tracker.isPlanScheduledForToday() &&
                                  tracker.planStartDate != null;
                              final effectiveStart = startsFuture
                                  ? DateTime(
                                      tracker.planStartDate!.year,
                                      tracker.planStartDate!.month,
                                      tracker.planStartDate!.day,
                                    )
                                  : nowDate;
                              final targetDate =
                                  tracker.estimatedCompletionDate!;
                              final normalizedTargetDate = DateTime(
                                targetDate.year,
                                targetDate.month,
                                targetDate.day,
                              );
                              final originalTargetDate =
                                  tracker.targetCompletionDate!;
                              final normalizedOriginalTargetDate = DateTime(
                                originalTargetDate.year,
                                originalTargetDate.month,
                                originalTargetDate.day,
                              );
                              final finishEstimateExtended =
                                  normalizedTargetDate.isAfter(
                                    normalizedOriginalTargetDate,
                                  );
                              final remaining =
                                  normalizedTargetDate
                                      .difference(effectiveStart)
                                      .inDays +
                                  1;
                              final startPrefix = startsFuture
                                  ? 'Starts tomorrow (${_formatDate(effectiveStart)}) · '
                                  : '';
                              final targetLabel =
                                  tracker.planMode == QadaPlanMode.steadyPace
                                  ? 'Estimated finish'
                                  : 'Target';
                              const prayers = [
                                'Fajr',
                                'Dhuhr',
                                'Asr',
                                'Maghrib',
                                'Isha',
                              ];
                              final totalDailyQuota = prayers.fold<int>(
                                0,
                                (total, prayer) =>
                                    total + tracker.getDailyQuotaFor(prayer),
                              );
                              final planStyle =
                                  tracker.planMode == QadaPlanMode.steadyPace
                                  ? 'Keep pace'
                                  : 'Keep deadline';
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$targetLabel: ${_formatDate(targetDate)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (tracker.planMode ==
                                          QadaPlanMode.steadyPace &&
                                      finishEstimateExtended)
                                    Text(
                                      'Original goal: ${_formatDate(originalTargetDate)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$startPrefix$remaining days · $planStyle · $totalDailyQuota Qada per day',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.grey.shade400
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                  Theme(
                                    data: Theme.of(context).copyWith(
                                      dividerColor: Colors.transparent,
                                    ),
                                    child: ExpansionTile(
                                      dense: true,
                                      visualDensity: VisualDensity.compact,
                                      tilePadding: EdgeInsets.zero,
                                      childrenPadding: EdgeInsets.zero,
                                      leading: Icon(
                                        Icons.list_alt_outlined,
                                        color: isDark
                                            ? const Color(0xFFE5A93C)
                                            : const Color(0xFFB77900),
                                        size: 18,
                                      ),
                                      title: const Text(
                                        'Daily breakdown',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: const Text(
                                        'Quotas and prayer pairings',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      children: [
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: prayers
                                              .where(
                                                (prayer) =>
                                                    tracker.getDailyQuotaFor(
                                                      prayer,
                                                    ) >
                                                    0,
                                              )
                                              .map((prayer) {
                                                final quota = tracker
                                                    .getDailyQuotaFor(prayer);
                                                final assigned = tracker
                                                    .getAssignedCurrentPrayer(
                                                      prayer,
                                                    );
                                                return Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFB77900)
                                                            .withValues(
                                                              alpha: isDark
                                                                  ? 0.22
                                                                  : 0.12,
                                                            ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '$prayer: +$quota / day (with $assigned)',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: isDark
                                                          ? const Color(
                                                              0xFFE5A93C,
                                                            )
                                                          : const Color(
                                                              0xFF8A5B00,
                                                            ),
                                                    ),
                                                  ),
                                                );
                                              })
                                              .toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Clear pending Qada?'),
                        content: Text(
                          'This will permanently remove all ${pending.length} pending Qada entries. They will not be marked as completed, and completed Qada history will remain.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            style: FilledButton.styleFrom(
                              backgroundColor: Theme.of(dialogContext)
                                  .colorScheme
                                  .errorContainer,
                              foregroundColor: Theme.of(dialogContext)
                                  .colorScheme
                                  .onErrorContainer,
                            ),
                            child: const Text('Clear pending'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      await tracker.clearPendingQada();
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Clear pending Qada'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(
                      color: theme.colorScheme.error.withValues(alpha: 0.5),
                    ),
                    minimumSize: const Size.fromHeight(42),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ...grouped.entries.map(
                (entry) => _QadaPrayerSection(
                  prayer: entry.key,
                  items: entry.value,
                  tracker: tracker,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _showCreateQadaDialog(
  BuildContext context,
  PrayerTrackerState tracker,
) async {
  final prayers = const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  final controllers = {
    for (final prayer in prayers) prayer: TextEditingController(text: '0'),
  };

  void applyPreset(int amount, StateSetter setState) {
    setState(() {
      for (final p in prayers) {
        final current = int.tryParse(controllers[p]!.text) ?? 0;
        final next = (current + amount).clamp(0, 10000);
        controllers[p]!.text = '$next';
      }
    });
  }

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        final totalCount = prayers.fold<int>(
          0,
          (sum, p) => sum + (int.tryParse(controllers[p]!.text) ?? 0),
        );

        return AlertDialog(
          title: const Text('Add Qada Prayers'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Add missed prayers to your tracker. Use presets or type an exact number.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('+1 Week'),
                      onPressed: () => applyPreset(7, setDialogState),
                    ),
                    ActionChip(
                      label: const Text('+1 Month'),
                      onPressed: () => applyPreset(30, setDialogState),
                    ),
                    ActionChip(
                      label: const Text('+1 Year'),
                      onPressed: () => applyPreset(365, setDialogState),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ...prayers.map((prayer) {
                  final ctrl = controllers[prayer]!;
                  final count = int.tryParse(ctrl.text) ?? 0;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            prayer,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        IconButton(
                          iconSize: 20,
                          onPressed: count <= 0
                              ? null
                              : () {
                                  setDialogState(() {
                                    ctrl.text =
                                        '${(count - 1).clamp(0, 10000)}';
                                  });
                                },
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        SizedBox(
                          width: 55,
                          child: TextField(
                            controller: ctrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            decoration: const InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (val) {
                              setDialogState(() {
                                final parsed = int.tryParse(val) ?? 0;
                                if (parsed > 10000) {
                                  ctrl.text = '10000';
                                }
                              });
                            },
                          ),
                        ),
                        IconButton(
                          iconSize: 20,
                          onPressed: count >= 10000
                              ? null
                              : () {
                                  setDialogState(() {
                                    ctrl.text =
                                        '${(count + 1).clamp(0, 10000)}';
                                  });
                                },
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: totalCount <= 0
                  ? null
                  : () async {
                      for (final p in prayers) {
                        final count = int.tryParse(controllers[p]!.text) ?? 0;
                        if (count > 0) {
                          await tracker.addManualQada(p, count: count);
                        }
                      }
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                    },
              child: Text(totalCount > 0 ? 'Add ($totalCount)' : 'Add'),
            ),
          ],
        );
      },
    ),
  );
  for (final c in controllers.values) {
    c.dispose();
  }
}

Future<void> _showPlanSetupDialog(
  BuildContext context,
  PrayerTrackerState tracker, {
  bool isAfterIsha = false,
}) async {
  final initialNow = _prayerClock();
  final todayDate = DateTime(initialNow.year, initialNow.month, initialNow.day);
  final tomorrowDate = todayDate.add(const Duration(days: 1));

  final savedStart = tracker.planStartDate == null
      ? null
      : DateTime(
          tracker.planStartDate!.year,
          tracker.planStartDate!.month,
          tracker.planStartDate!.day,
        );
  final hasFutureSavedStart =
      savedStart != null && savedStart.isAfter(todayDate);

  // Soft hybrid default: pre-select Tomorrow if saved for tomorrow OR if past Isha.
  var startFromTomorrow = hasFutureSavedStart || isAfterIsha;
  var initialStart = startFromTomorrow ? tomorrowDate : todayDate;

  DateTime selectedDate;
  if (tracker.targetCompletionDate != null) {
    final savedTarget = DateTime(
      tracker.targetCompletionDate!.year,
      tracker.targetCompletionDate!.month,
      tracker.targetCompletionDate!.day,
    );
    selectedDate = savedTarget.isBefore(initialStart)
        ? initialStart
        : savedTarget;
  } else {
    selectedDate = initialStart.add(const Duration(days: 179));
  }

  final pairings = Map<String, String>.from(tracker.customPairings);
  var planMode = tracker.planMode;
  const prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  const presetDurations = [
    (label: '1 Week', days: 7),
    (label: '1 Month', days: 30),
    (label: '3 Months', days: 90),
    (label: '6 Months', days: 180),
    (label: '1 Year', days: 365),
    (label: '2 Years', days: 730),
  ];

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final startDate = startFromTomorrow ? tomorrowDate : todayDate;
        final targetDate = DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day,
        );
        final days = targetDate.difference(startDate).inDays + 1;

        // Check if any current prayer has > 2 Qada assigned to it per day
        var hasBurnoutRisk = false;
        final dailyNeededByAssigned = <String, int>{};
        for (final qp in prayers) {
          final pending = tracker.getPendingCountFor(qp);
          final quotaForThisQada = days <= 0
              ? pending
              : (pending / days).ceil().clamp(0, pending);
          final assigned = pairings[qp] ?? qp;
          dailyNeededByAssigned[assigned] =
              (dailyNeededByAssigned[assigned] ?? 0) + quotaForThisQada;
        }

        for (final count in dailyNeededByAssigned.values) {
          if (count > 2) {
            hasBurnoutRisk = true;
            break;
          }
        }
        final customPairingSummary = pairings.entries
            .where((entry) => entry.key != entry.value)
            .map((entry) => '${entry.key} with ${entry.value}')
            .join(' · ');

        return AlertDialog(
          title: const Text('Qada Completion Plan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose how to pace your Qada and when to start.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Pace preference',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                SegmentedButton<QadaPlanMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: QadaPlanMode.fixedDeadline,
                      label: Text(
                        'Keep deadline',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    ButtonSegment(
                      value: QadaPlanMode.steadyPace,
                      label: Text('Keep pace', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                  selected: {planMode},
                  onSelectionChanged: (selection) {
                    setDialogState(() => planMode = selection.first);
                  },
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: isDark ? 0.35 : 0.55,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    planMode == QadaPlanMode.fixedDeadline
                        ? 'Daily quotas adjust when needed to meet your target date.'
                        : 'Daily quotas stay steady. If you miss a day, the estimated finish moves later; your original goal date stays unchanged.',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Start',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Today', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Tomorrow', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  selected: {startFromTomorrow},
                  onSelectionChanged: (selection) {
                    final nextTomorrow = selection.first;
                    if (nextTomorrow == startFromTomorrow) return;
                    setDialogState(() {
                      final delta = nextTomorrow ? 1 : -1;
                      final nextStart = nextTomorrow ? tomorrowDate : todayDate;
                      final shifted = targetDate.add(Duration(days: delta));
                      startFromTomorrow = nextTomorrow;
                      selectedDate = shifted.isBefore(nextStart)
                          ? nextStart
                          : shifted;
                    });
                  },
                ),
                if (isAfterIsha) ...[
                  const SizedBox(height: 6),
                  Text(
                    "It's past Isha, so starting tomorrow is pre-selected.",
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                const Text(
                  'Timeframe',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: presetDurations.map((preset) {
                    final isSelected = days == preset.days;
                    return ActionChip(
                      label: Text(
                        preset.label,
                        style: TextStyle(
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected ? theme.colorScheme.primary : null,
                        ),
                      ),
                      backgroundColor: isSelected
                          ? theme.colorScheme.primary.withValues(
                              alpha: isDark ? 0.22 : 0.12,
                            )
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : (isDark
                                  ? const Color(0x33FFFFFF)
                                  : const Color(0x1F000000)),
                      ),
                      onPressed: () {
                        setDialogState(() {
                          selectedDate = startDate.add(
                            Duration(days: preset.days - 1),
                          );
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.event_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${planMode == QadaPlanMode.steadyPace ? 'Original goal' : 'Finish by'} ${_formatDate(selectedDate)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${startFromTomorrow ? 'Starts tomorrow' : 'Starts today'} · $days days',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: targetDate.isBefore(startDate)
                              ? startDate
                              : targetDate,
                          firstDate: startDate,
                          lastDate: todayDate.add(const Duration(days: 3650)),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            selectedDate = picked;
                          });
                        }
                      },
                      child: const Text('Change'),
                    ),
                  ],
                ),
                if (hasBurnoutRisk) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB77900)
                          .withValues(alpha: isDark ? 0.16 : 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFB77900)
                            .withValues(alpha: isDark ? 0.4 : 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: isDark
                              ? const Color(0xFFE5A93C)
                              : const Color(0xFFB77900),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'This pace requires more than 2 Qada per prayer session. Consider extending your timeframe to keep your habit sustainable and stress-free.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? const Color(0xFFE5A93C)
                                  : const Color(0xFF8A5B00),
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    initiallyExpanded: pairings.entries.any(
                      (entry) => entry.key != entry.value,
                    ),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.link_outlined,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                    title: const Text(
                      'Prayer pairing',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      customPairingSummary.isEmpty
                          ? 'Pair each Qada with a daily prayer'
                          : customPairingSummary,
                      style: const TextStyle(fontSize: 11),
                    ),
                    children: [
                      ...prayers.map((qadaPrayer) {
                        final assigned = pairings[qadaPrayer] ?? qadaPrayer;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Qada $qadaPrayer',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: theme
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0x22FFFFFF)
                                        : const Color(0x18000000),
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: assigned,
                                    isDense: true,
                                    icon: const Icon(
                                      Icons.arrow_drop_down_rounded,
                                      size: 20,
                                    ),
                                    dropdownColor: theme.cardTheme.color,
                                    borderRadius: BorderRadius.circular(14),
                                    items: prayers.map((p) {
                                      return DropdownMenuItem<String>(
                                        value: p,
                                        child: Text(
                                          p,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setDialogState(() {
                                          pairings[qadaPrayer] = val;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final startDate = startFromTomorrow ? tomorrowDate : todayDate;
                await tracker.setTargetCompletionDate(
                  selectedDate,
                  startDate: startDate,
                  mode: planMode,
                );
                for (final p in prayers) {
                  await tracker.setPrayerPairing(p, pairings[p] ?? p);
                }
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text('Save Plan'),
            ),
          ],
        );
      },
    ),
  );
}

class _QadaPrayerSection extends StatelessWidget {
  const _QadaPrayerSection({
    required this.prayer,
    required this.items,
    required this.tracker,
  });

  final String prayer;
  final List<QadaItem> items;
  final PrayerTrackerState tracker;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final week = items
        .where((item) => now.difference(item.missedAt).inDays < 7)
        .toList();
    final month = items.where((item) {
      final age = now.difference(item.missedAt).inDays;
      return age >= 7 && age < 31;
    }).toList();
    final older = items
        .where((item) => now.difference(item.missedAt).inDays >= 31)
        .toList();
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          prayer,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Text(
            '${items.length}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        children: [
          _QadaPeriod(title: 'This week', items: week, tracker: tracker),
          _QadaPeriod(title: 'This month', items: month, tracker: tracker),
          _QadaPeriod(title: 'Older', items: older, tracker: tracker),
        ],
      ),
    );
  }
}

class _QadaPeriod extends StatelessWidget {
  const _QadaPeriod({
    required this.title,
    required this.items,
    required this.tracker,
  });

  final String title;
  final List<QadaItem> items;
  final PrayerTrackerState tracker;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text('$title (${items.length})'),
      initiallyExpanded: items.isNotEmpty,
      children: items.isEmpty
          ? [const ListTile(title: Text('None'))]
          : items.map((item) {
              return ListTile(
                leading: const Icon(Icons.history, color: Color(0xFFC53929)),
                title: Text(
                  item.isManual
                      ? 'Date not recorded'
                      : 'Missed on ${item.date}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.isManual)
                      IconButton(
                        tooltip: 'Remove Qada',
                        onPressed: () async {
                          final remove = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Remove Qada?'),
                              content: const Text(
                                'This manually added Qada will be deleted.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Remove'),
                                ),
                              ],
                            ),
                          );
                          if (remove == true) {
                            await tracker.removeManualQada(item);
                          }
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    FilledButton.tonal(
                      onPressed: () => tracker.completeQadaItem(item),
                      child: const Text('Make up'),
                    ),
                  ],
                ),
              );
            }).toList(),
    );
  }
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: PrayerTrackerState.instance,
      builder: (context, _) {
        final tracker = PrayerTrackerState.instance;
        return Scaffold(
          appBar: AppBar(
            title: const Text('History'),
            backgroundColor: Colors.transparent,
          ),
          body: FutureBuilder<List<CompletedPrayer>>(
            future: tracker.completedHistory(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: Text('Loading history...'));
              }
              final completed = snapshot.data!;
              final nowDayStr = DateTime.now()
                  .toLocal()
                  .toIso8601String()
                  .substring(0, 10);

              // Collect all days represented in history (and include today if not empty)
              final daysSet = <String>{nowDayStr};
              for (final c in completed) {
                if (c.prayerDay.isNotEmpty &&
                    c.prayerDay != 'unknown' &&
                    c.prayerDay != 'Date not recorded') {
                  daysSet.add(c.prayerDay);
                }
                final completedDayStr = c.completedAt
                    .toLocal()
                    .toIso8601String()
                    .substring(0, 10);
                daysSet.add(completedDayStr);
              }
              final sortedDays = daysSet.toList()
                ..sort((a, b) => b.compareTo(a));

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: sortedDays.map((dayStr) {
                  const fivePrayers = [
                    'Fajr',
                    'Dhuhr',
                    'Asr',
                    'Maghrib',
                    'Isha',
                  ];

                  // 1. Daily 5 prayers status for this day
                  final dailyStatuses = fivePrayers.map((p) {
                    // Check if completed on time
                    final onTimeRecord = completed
                        .where(
                          (item) =>
                              item.prayer == p &&
                              item.prayerDay == dayStr &&
                              !item.isQada,
                        )
                        .firstOrNull;

                    if (onTimeRecord != null) {
                      return (prayer: p, status: 'on_time');
                    }

                    // Check if made up as qada
                    final madeUpQada = completed
                        .where(
                          (item) =>
                              item.prayer == p &&
                              item.prayerDay == dayStr &&
                              item.isQada,
                        )
                        .firstOrNull;

                    if (madeUpQada != null) {
                      return (prayer: p, status: 'made_up');
                    }

                    // Check if pending automatic qada for this day (missed)
                    final isPendingMissed = tracker.qadaList.any(
                      (item) =>
                          item.prayer == p &&
                          item.date == dayStr &&
                          !item.isMadeUp,
                    );

                    if (isPendingMissed) {
                      return (prayer: p, status: 'missed');
                    }

                    // For today, check if it's already marked in RAM
                    if (dayStr == nowDayStr) {
                      final doneInRam = tracker.isPrayerDone(p, DateTime.now());
                      if (doneInRam) {
                        return (prayer: p, status: 'on_time');
                      }
                    }

                    return (prayer: p, status: 'unrecorded');
                  }).toList();

                  // 2. Qada completed on this date that is NOT of this day's daily prayers (historical backlog / catch-up)
                  final backlogCompleted = completed.where((item) {
                    final completedDate = item.completedAt
                        .toLocal()
                        .toIso8601String()
                        .substring(0, 10);
                    if (completedDate != dayStr) return false;
                    // Exclude if it's this day's own daily prayer that was made up
                    if (item.prayerDay == dayStr) return false;
                    return item.isQada;
                  }).toList();

                  // Group backlog prayers: e.g. Fajr (x3)
                  final backlogCounts = <String, int>{};
                  for (final item in backlogCompleted) {
                    backlogCounts[item.prayer] =
                        (backlogCounts[item.prayer] ?? 0) + 1;
                  }

                  final isToday = dayStr == nowDayStr;
                  final displayTitle = isToday ? 'Today ($dayStr)' : dayStr;

                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ExpansionTile(
                      initiallyExpanded: isToday,
                      title: Text(
                        displayTitle,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      children: [
                        _DailyPrayersBox(
                          title: isToday ? "Today's prayers" : 'Daily prayers',
                          items: dailyStatuses,
                        ),
                        _BacklogQadaBox(
                          title: 'Qada completed',
                          counts: backlogCounts,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        );
      },
    );
  }
}

class _DailyPrayersBox extends StatelessWidget {
  const _DailyPrayersBox({required this.title, required this.items});
  final String title;
  final List<({String prayer, String status})> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...items.map((item) {
            final (icon, color, labelText) = switch (item.status) {
              'on_time' => (
                Icons.check_circle_outline,
                const Color(0xFF218739),
                'On time',
              ),
              'made_up' => (Icons.history, const Color(0xFFB77900), 'Made up'),
              'missed' => (
                Icons.warning_amber_outlined,
                const Color(0xFFC53929),
                'Missed',
              ),
              _ => (Icons.remove_circle_outline, Colors.grey, 'Pending'),
            };

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 8),
                  Text(
                    item.prayer,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: item.status == 'unrecorded' ? Colors.grey : null,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      labelText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _BacklogQadaBox extends StatelessWidget {
  const _BacklogQadaBox({required this.title, required this.counts});
  final String title;
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    if (counts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '$title: None',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ),
      );
    }

    const prayerOrder = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
    final sortedPrayers = counts.keys.toList()
      ..sort((a, b) {
        final ai = prayerOrder.indexOf(a);
        final bi = prayerOrder.indexOf(b);
        return (ai == -1 ? 99 : ai).compareTo(bi == -1 ? 99 : bi);
      });

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...sortedPrayers.map((p) {
            final count = counts[p]!;
            final displayLabel = count > 1 ? '$p (x$count)' : p;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.history, size: 16, color: Color(0xFFB77900)),
                  const SizedBox(width: 8),
                  Text(
                    displayLabel,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB77900).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Made up',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB77900),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PrayerCard extends StatelessWidget {
  const _PrayerCard({
    required this.prayer,
    required this.localTimes,
    required this.status,
    required this.tier,
    required this.isDone,
    required this.onToggleDone,
    required this.onConfirmMissedOnTime,
    required this.onConfirmMissedLate,
  });

  final PrayerWindow prayer;
  final ({DateTime start, DateTime end}) localTimes;
  final PrayerStatus status;
  final PrayerTier? tier;
  final bool isDone;
  final VoidCallback onToggleDone;
  final VoidCallback onConfirmMissedOnTime;
  final VoidCallback onConfirmMissedLate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPast = status == PrayerStatus.past;
    final isMissed = isPast && !isDone;
    final isUpcoming = status == PrayerStatus.upcoming;
    final isInactive = isMissed || isUpcoming;
    final tierColor = _tierColor(tier);

    final statusText = isDone
        ? 'Completed'
        : isMissed
        ? 'Missed (Qada)'
        : _tierLabel(status, tier);

    final scheduledQadas = PrayerTrackerState.instance.getScheduledQadaFor(
      prayer.prayer,
    );

    return Card(
      elevation: 0,
      color: isDone
          ? (isDark ? const Color(0xFF1B2F25) : const Color(0xFFF0F7F4))
          : isInactive
          ? (isDark ? const Color(0xFF161B18) : const Color(0xFFF9F9F9))
          : theme.cardTheme.color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDone
              ? (isDark ? const Color(0xFF2E5E4A) : const Color(0xFFD3E7DE))
              : isInactive
              ? (isDark ? const Color(0x14FFFFFF) : const Color(0x0F000000))
              : (isDark ? const Color(0x22FFFFFF) : const Color(0x18000000)),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isDone
                    ? (isDark
                          ? const Color(0xFF1D3B2D)
                          : const Color(0xFFE8F5E9))
                    : isInactive
                    ? (isDark ? const Color(0xFF222825) : Colors.grey.shade100)
                    : tierColor.withValues(alpha: isDark ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDone
                      ? (isDark
                            ? const Color(0xFF387B5C)
                            : const Color(0xFFC8E6C9))
                      : isInactive
                      ? Colors.transparent
                      : tierColor.withValues(alpha: isDark ? 0.35 : 0.25),
                  width: 1,
                ),
              ),
              child: Icon(
                isDone
                    ? Icons.check_rounded
                    : isMissed
                    ? Icons.history_rounded
                    : isUpcoming
                    ? Icons.schedule_rounded
                    : _tierIcon(tier),
                color: isDone
                    ? (isDark
                          ? const Color(0xFF72C79D)
                          : const Color(0xFF2D6A4F))
                    : isInactive
                    ? (isDark ? Colors.grey.shade600 : Colors.grey.shade500)
                    : tierColor,
                size: 20,
              ),
            ),
            title: Text(
              prayer.prayer,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: isDone
                    ? (isDark
                          ? const Color(0xFF86D4AE)
                          : const Color(0xFF1B4D3E))
                    : isInactive
                    ? (isDark ? Colors.grey.shade600 : Colors.grey.shade500)
                    : null,
              ),
            ),
            subtitle: Text(
              '${_formatTime(localTimes.start)} – '
              '${_formatTime(localTimes.end)}'
              '${prayer.endsOnDifferentLocalDate ? ' (tomorrow)' : ''}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  statusText,
                  style: TextStyle(
                    color: isDone
                        ? (isDark
                              ? const Color(0xFF72C79D)
                              : const Color(0xFF218739))
                        : isMissed
                        ? (isDark ? Colors.grey.shade500 : Colors.grey.shade600)
                        : tierColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    isDone ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: isDone
                        ? (isDark
                              ? const Color(0xFF72C79D)
                              : const Color(0xFF218739))
                        : isInactive
                        ? (isDark ? Colors.grey.shade700 : Colors.grey.shade400)
                        : (isDark
                              ? Colors.grey.shade600
                              : Colors.grey.shade400),
                    size: 26,
                  ),
                  tooltip: isMissed
                      ? 'Confirm this prayer was performed'
                      : isUpcoming
                      ? 'Available when the prayer time begins'
                      : (isDone ? 'Mark as not prayed' : 'Mark as prayed'),
                  onPressed: isMissed
                      ? () => _confirmMissedPrayer(context)
                      : isUpcoming
                      ? null
                      : onToggleDone,
                ),
              ],
            ),
          ),
          if (scheduledQadas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  const Text(
                    'Qada goal:',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Wrap(
                    spacing: 6,
                    children: scheduledQadas.map((qadaPrayer) {
                      final isQadaDone = PrayerTrackerState.instance
                          .isPlanQadaDoneForToday(prayer.prayer, qadaPrayer);
                      final quota = PrayerTrackerState.instance
                          .getDailyQuotaFor(qadaPrayer);
                      final completedToday = PrayerTrackerState.instance
                          .getTodayCompletedPlanQadaCount(
                            prayer.prayer,
                            qadaPrayer,
                          );
                      return _InteractiveQadaPill(
                        currentPrayer: prayer.prayer,
                        qadaPrayer: qadaPrayer,
                        isDone: isQadaDone,
                        quota: quota,
                        completedToday: completedToday,
                        onComplete: (count) {
                          PrayerTrackerState.instance.completePlanQada(
                            prayer.prayer,
                            qadaPrayer,
                            count: count,
                          );
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmMissedPrayer(BuildContext context) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Record ${prayer.prayer}'),
        content: Text(
          'Did you pray ${prayer.prayer} on time during its window, or make it up late?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop('late'),
            child: const Text('Prayed late'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('on_time'),
            child: const Text('Prayed on time'),
          ),
        ],
      ),
    );

    if (choice == 'on_time') {
      onConfirmMissedOnTime();
    } else if (choice == 'late') {
      onConfirmMissedLate();
    }
  }

  Color _tierColor(PrayerTier? tier) => switch (tier) {
    PrayerTier.green => const Color(0xFF218739),
    PrayerTier.yellow => const Color(0xFFB77900),
    PrayerTier.red => const Color(0xFFC53929),
    null => Colors.grey,
  };

  IconData _tierIcon(PrayerTier? tier) => switch (tier) {
    PrayerTier.green => Icons.check_circle_outline,
    PrayerTier.yellow => Icons.access_time,
    PrayerTier.red => Icons.warning_amber_outlined,
    null => Icons.schedule_outlined,
  };

  String _tierLabel(PrayerStatus status, PrayerTier? tier) => switch (tier) {
    PrayerTier.green => 'Early',
    PrayerTier.yellow => 'Normal',
    PrayerTier.red => prayer.prayer == 'Isha' ? 'Past midnight' : 'Ending soon',
    null => status == PrayerStatus.past ? 'Past' : 'Upcoming',
  };
}

class _InteractiveQadaPill extends StatefulWidget {
  const _InteractiveQadaPill({
    required this.currentPrayer,
    required this.qadaPrayer,
    required this.isDone,
    required this.quota,
    required this.completedToday,
    required this.onComplete,
  });

  final String currentPrayer;
  final String qadaPrayer;
  final bool isDone;
  final int quota;
  final int completedToday;
  final void Function(int count) onComplete;

  @override
  State<_InteractiveQadaPill> createState() => _InteractiveQadaPillState();
}

class _InteractiveQadaPillState extends State<_InteractiveQadaPill>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
    _scaleAnim = Tween<double>(
      begin: 1.0,
      end: 1.15,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (widget.isDone) return;

    // If quota > 1, show a small bottom sheet / picker dialog allowing the user
    // to choose how many they completed (e.g. 1 out of 5, or all 5).
    final pendingCount = PrayerTrackerState.instance.getPendingCountFor(
      widget.qadaPrayer,
    );
    final remainingForQuota = (widget.quota - widget.completedToday).clamp(
      1,
      pendingCount,
    );

    if (remainingForQuota > 1) {
      final selectedCount = await showDialog<int>(
        context: context,
        builder: (dialogContext) {
          int count = remainingForQuota;
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text('Make up ${widget.qadaPrayer}'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Target for this session: $remainingForQuota ${widget.qadaPrayer}. How many did you pray?',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: count <= 1
                              ? null
                              : () => setDialogState(() => count--),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$count',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: count >= remainingForQuota
                              ? null
                              : () => setDialogState(() => count++),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, count),
                    child: Text('Confirm ($count)'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (selectedCount != null && selectedCount > 0) {
        await _animCtrl.forward();
        await _animCtrl.reverse();
        widget.onComplete(selectedCount);
      }
    } else {
      await _animCtrl.forward();
      await _animCtrl.reverse();
      widget.onComplete(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amberColor = isDark
        ? const Color(0xFFE5A93C)
        : const Color(0xFFB77900);

    // Text formatting: only show text without duplicate check symbol
    // e.g. "Dhuhr (+5)" when pending, or "Dhuhr (5/5)" when done
    String label;
    if (widget.quota > 1) {
      if (widget.isDone) {
        label = '${widget.qadaPrayer} (${widget.quota}/${widget.quota})';
      } else if (widget.completedToday > 0) {
        label =
            '${widget.qadaPrayer} (${widget.completedToday}/${widget.quota})';
      } else {
        label = '${widget.qadaPrayer} (+${widget.quota})';
      }
    } else {
      label = widget.qadaPrayer;
    }

    return ScaleTransition(
      scale: _scaleAnim,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.isDone ? null : _handleTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: widget.isDone
                  ? amberColor.withValues(alpha: 0.22)
                  : amberColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.isDone
                    ? amberColor
                    : amberColor.withValues(alpha: 0.4),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.isDone ? Icons.check : Icons.history,
                  size: 13,
                  color: amberColor,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: amberColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _madhabLabel(Madhab madhab) =>
    madhab == Madhab.hanafi ? 'Hanafi' : 'Standard';

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

String _formatTime(DateTime time) {
  final hour = time.hour == 0 || time.hour == 12 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final period = time.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $period';
}
