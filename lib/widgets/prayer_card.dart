import 'package:flutter/material.dart';

import '../prayer/prayer_schedule.dart';
import '../prayer/prayer_tier.dart';
import '../prayer/qada_state.dart';
import '../utils/formatters.dart';
import 'qada_widgets.dart';

class PrayerCard extends StatelessWidget {
  const PrayerCard({
    super.key,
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
              ? (isDark ? const Color(0xFF2E5E4A) : const Color.fromARGB(255, 114, 168, 143))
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
                          : const Color.fromARGB(255, 166, 231, 171))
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
                          : const Color(0xFF1B4D3E))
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
              '${formatTime(localTimes.start)} – '
              '${formatTime(localTimes.end)}'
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
                              : const Color(0xFF1B4D3E))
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
                              : const Color(0xFF1B4D3E))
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
                      return InteractiveQadaPill(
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
