import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';

import '../debug/debug_clock.dart';
import '../prayer/location_service.dart';
import '../prayer/prayer_schedule.dart';
import '../prayer/qada_state.dart';
import '../widgets/city_selector.dart';

Future<void> showFirstLaunchWizard({
  required BuildContext context,
  required PrayerCity initialCity,
  required PrayerCalculationMethod calculationMethod,
  required Madhab madhab,
  required PrayerLiveController controller,
  required ValueChanged<PrayerCity>? onCityChanged,
  required Future<void> Function() promptAndSyncReminders,
}) async {
  final tracker = PrayerTrackerState.instance;
  var step = 0; // 0: Select City, 1: Check Today's Prayers
  var selectedCity = initialCity;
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
            title: const Text('Welcome to QadaPath'),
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
                              useDetected = await confirmApproximateGpsLocation(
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
                                gpsNotice = locationErrorMessage(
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
                  key: ValueKey(selectedCity.isGps ? 'gps' : selectedCity.name),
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
                  onCityChanged?.call(selectedCity);
                  controller.city = selectedCity;
                  if (selectedCity.isGps) {
                    await tracker.saveGpsCity(selectedCity);
                  } else {
                    await tracker.clearGpsCity();
                    await tracker.setSelectedCity(selectedCity.name);
                  }

                  // Recompute schedule for the selected city
                  final windows = controller.state.displayWindows;
                  final statuses = controller.state.statuses;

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
                      calculationMethod: calculationMethod,
                      madhab: madhab,
                      now: prayerClock(),
                    );
                    await promptAndSyncReminders();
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
                  controller.state.displayWindows,
                  controller.state.statuses,
                  city: controller.state.schedule.city,
                  calculationMethod: calculationMethod,
                  madhab: madhab,
                  now: controller.state.now,
                );
                await promptAndSyncReminders();
              },
              child: const Text('Get Started'),
            ),
          ],
        );
      },
    ),
  );
}
