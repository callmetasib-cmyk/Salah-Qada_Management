import 'package:flutter_test/flutter_test.dart';
import 'package:salah_qada_tracker/prayer/qada_state.dart';
import 'package:salah_qada_tracker/screens/history_screen.dart';

void main() {
  test('history includes dates with cleared missed prayers', () {
    final days = historyDayKeys(
      today: '2026-12-14',
      completed: [
        CompletedPrayer(
          prayer: 'Fajr',
          prayerDay: '2026-12-12',
          completedAt: DateTime(2026, 12, 12, 8),
          isQada: false,
        ),
      ],
      qadaItems: [
        QadaItem(
          prayer: 'Fajr',
          date: '2026-12-13',
          missedAt: DateTime(2026, 12, 13, 8),
          source: 'automatic',
          isDismissed: true,
        ),
        QadaItem(
          prayer: 'Isha',
          date: 'Date not recorded',
          missedAt: DateTime(2026, 12, 14),
          source: 'manual',
        ),
      ],
    );

    expect(days, ['2026-12-14', '2026-12-13', '2026-12-12']);
  });
}
