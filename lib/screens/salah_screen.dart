import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';

import '../debug/debug_clock.dart';
import '../prayer/prayer_schedule.dart';
import '../prayer/qada_state.dart';
import '../reminders/reminder_scheduler.dart';
import '../reminders/reminder_strings.dart';
import '../widgets/prayer_card.dart';
import '../widgets/salah_dial_visualizer.dart';
import 'onboarding_screen.dart';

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
      clock: prayerClock,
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

  Future<void> _showFirstLaunchWizard() => showFirstLaunchWizard(
    context: context,
    initialCity: widget.city,
    calculationMethod: widget.calculationMethod,
    madhab: widget.madhab,
    controller: _controller,
    onCityChanged: widget.onCityChanged,
    promptAndSyncReminders: _promptAndSyncRemindersAfterOnboarding,
  );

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
        now: prayerClock(),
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
          now: prayerClock(),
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
                title: const Text('QadaPath'),
                backgroundColor: Colors.transparent,
              ),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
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
                        child: PrayerCard(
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
                                now: prayerClock(),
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
