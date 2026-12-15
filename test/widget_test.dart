import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:salah_qada_tracker/main.dart';

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  testWidgets('uses parchment light and deep dark theme palettes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SalahQadaApp());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.scaffoldBackgroundColor, const Color(0xFFF3EBDD));
    expect(app.theme!.cardTheme.color, const Color(0xFFFCF8F0));
    expect(app.darkTheme!.scaffoldBackgroundColor, const Color(0xFF080B09));
    expect(app.darkTheme!.cardTheme.color, const Color(0xFF101612));
  });

  testWidgets('renders the QadaPath home shell', (WidgetTester tester) async {
    await tester.pumpWidget(const SalahQadaApp());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('QadaPath'), findsOneWidget);
    expect(find.text('Assalamu alaikum'), findsNothing);
    expect(
      find.text(
        'Stay mindful of each salah and keep your qada journey organized.',
      ),
      findsNothing,
    );
    expect(find.text("Today's prayers"), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('Fajr'), findsOneWidget);
    expect(find.text('Dhuhr'), findsOneWidget);
    expect(find.text('Asr'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('Maghrib'), findsOneWidget);
    expect(find.text('Isha'), findsOneWidget);

    await tester.tap(find.text('Qada'));
    await tester.pumpAndSettle();
    expect(find.text('Qada tracker'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('History'), findsWidgets);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Prayer calculations'), findsOneWidget);
    expect(find.text('City / Location'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -1600));
    await tester.pumpAndSettle();
    expect(find.text('Schedule demo (1m / 2m)'), findsNothing);
    expect(find.text('List pending reminders'), findsNothing);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Open-source licenses'), findsOneWidget);
  });
}
