import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';

import '../debug/debug_clock.dart';
import '../prayer/prayer_schedule.dart';
import '../prayer/qada_state.dart';
import '../utils/formatters.dart';
import '../widgets/qada_dialogs.dart';
import '../widgets/qada_widgets.dart';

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
    final now = prayerClock().toLocal();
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
            .where((item) => !item.isMadeUp && !item.isDismissed)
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
            onPressed: () => showCreateQadaDialog(context, tracker),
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
                  color: theme.colorScheme.primary.withValues(
                    alpha: isDark ? 0.16 : 0.08,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: theme.colorScheme.primary.withValues(
                        alpha: isDark ? 0.35 : 0.2,
                      ),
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
                              color: theme.colorScheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Pace & Schedule Plan',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: theme.colorScheme.primary,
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
                                      now: prayerClock(),
                                      calculationMethod:
                                          widget.calculationMethod!,
                                      madhab: widget.madhab!,
                                    );
                                showPlanSetupDialog(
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
                                  ? 'Starts tomorrow (${formatDate(effectiveStart)}) · '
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
                                    '$targetLabel: ${formatDate(targetDate)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (tracker.planMode ==
                                          QadaPlanMode.steadyPace &&
                                      finishEstimateExtended)
                                    Text(
                                      'Original goal: ${formatDate(originalTargetDate)}',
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
                          'This removes all ${pending.length} pending entries from your Qada mission without marking them completed. Dated missed prayers will remain in History. Manually added entries without dates will be deleted.',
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
                (entry) => QadaPrayerSection(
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
