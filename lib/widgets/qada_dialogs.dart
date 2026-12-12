import 'package:flutter/material.dart';

import '../debug/debug_clock.dart';
import '../prayer/qada_state.dart';
import '../utils/formatters.dart';

Future<void> showCreateQadaDialog(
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

Future<void> showPlanSetupDialog(
  BuildContext context,
  PrayerTrackerState tracker, {
  bool isAfterIsha = false,
}) async {
  final initialNow = prayerClock();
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
  var showPaceDescription = false;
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
        final paceDescription = planMode == QadaPlanMode.fixedDeadline
            ? 'Daily quotas adjust when needed to meet your target date.'
            : 'Daily quotas stay steady. If you miss a day, the estimated finish moves later; your original goal date stays unchanged.';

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
                Row(
                  children: [
                    const Text(
                      'Pace preference',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: showPaceDescription
                          ? 'Hide pace description'
                          : 'Show pace description',
                      onPressed: () {
                        setDialogState(() {
                          showPaceDescription = !showPaceDescription;
                        });
                      },
                      icon: const Icon(Icons.info_outline),
                      iconSize: 17,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                  ],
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
                if (showPaceDescription) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      paceDescription,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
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
                            '${planMode == QadaPlanMode.steadyPace ? 'Original goal' : 'Finish by'} ${formatDate(selectedDate)}',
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
