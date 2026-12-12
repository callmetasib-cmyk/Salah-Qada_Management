import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';

import '../debug/debug_clock.dart';
import '../prayer/location_service.dart';
import '../prayer/prayer_schedule.dart';
import '../prayer/qada_state.dart';
import '../reminders/reminder_planner.dart';
import '../reminders/reminder_scheduler.dart';
import '../reminders/reminder_strings.dart';

class RemindersSection extends StatefulWidget {
  const RemindersSection({
    super.key,
    required this.selectedCity,
    required this.calculationMethod,
    required this.madhab,
  });

  final PrayerCity selectedCity;
  final PrayerCalculationMethod calculationMethod;
  final Madhab madhab;

  @override
  State<RemindersSection> createState() => _RemindersSectionState();
}

class _RemindersSectionState extends State<RemindersSection> {
  Future<void> _updateAndSync(ReminderSettings next) async {
    final tracker = PrayerTrackerState.instance;
    await tracker.updateReminderSettings(next);
    await ReminderScheduler.instance.syncAll(
      city: widget.selectedCity,
      calculationMethod: widget.calculationMethod,
      madhab: widget.madhab,
      settings: next,
      now: prayerClock(),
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
        return Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.notifications_none_rounded),
            title: const Text(
              'Reminders',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            children: [
              if (!scheduler.notificationsEnabled) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB77900)
                          .withValues(alpha: isDark ? 0.16 : 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFB77900).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_off_outlined,
                          color: isDark
                              ? const Color(0xFFE5A93C)
                              : const Color(0xFFB77900),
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
                ),
              ] else if (!scheduler.exactAlarmsAllowed &&
                  settings.masterEnabled) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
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
                ),
              ],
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
                  await _updateAndSync(settings.copyWith(masterEnabled: val));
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
                  onChanged: (val) =>
                      _updateAndSync(settings.copyWith(endingSoonEnabled: val)),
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
                                settings.copyWith(perPrayerEnabled: updated),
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
            ],
          ),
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
}
