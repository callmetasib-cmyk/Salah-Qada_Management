import 'package:flutter/material.dart';

import '../prayer/qada_state.dart';
import '../widgets/history_widgets.dart';

List<String> historyDayKeys({
  required String today,
  required Iterable<CompletedPrayer> completed,
  required Iterable<QadaItem> qadaItems,
}) {
  final days = <String>{today};

  bool isRecordedDay(String day) =>
      day.isNotEmpty && day != 'unknown' && day != 'Date not recorded';

  for (final item in completed) {
    if (isRecordedDay(item.prayerDay)) {
      days.add(item.prayerDay);
    }
    days.add(
      item.completedAt.toLocal().toIso8601String().substring(0, 10),
    );
  }
  for (final item in qadaItems) {
    if (isRecordedDay(item.date)) {
      days.add(item.date);
    }
  }

  return days.toList()..sort((a, b) => b.compareTo(a));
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

              final sortedDays = historyDayKeys(
                today: nowDayStr,
                completed: completed,
                qadaItems: tracker.qadaList,
              );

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
                        DailyPrayersBox(
                          title: isToday ? "Today's prayers" : 'Daily prayers',
                          items: dailyStatuses,
                        ),
                        BacklogQadaBox(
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
