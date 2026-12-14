import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

import 'package:salah_qada_tracker/storage/local_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'upgrades schema version 2 prayer records with plan-day attribution',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'qada-db-migration-',
      );
      final file = File.fromUri(directory.uri.resolve('database.sqlite'));
      final oldDatabase = LocalDatabase(NativeDatabase(file));
      await oldDatabase.insertRecord(
        prayer: 'Isha',
        prayerDay: '2026-11-13',
        source: 'manual',
        createdAt: DateTime.utc(2026, 11, 13),
      );
      await oldDatabase.customStatement(
        'ALTER TABLE prayer_records DROP COLUMN plan_day',
      );
      await oldDatabase.customStatement(
        'ALTER TABLE prayer_records DROP COLUMN dismissed',
      );
      await oldDatabase.customStatement('PRAGMA user_version = 2');
      await oldDatabase.closeDatabase();

      final upgradedDatabase = LocalDatabase(NativeDatabase(file));
      addTearDown(() async {
        await upgradedDatabase.closeDatabase();
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });

      final records = await upgradedDatabase.getAllRecords();
      expect(records.single.planDay, isNull);
      expect(records.single.dismissed, isFalse);
      await upgradedDatabase.setCompleted(
        records.single.id,
        true,
        DateTime.utc(2026, 11, 14, 0, 48),
        planDay: '2026-11-13',
      );
      expect(
        (await upgradedDatabase.getAllRecords()).single.planDay,
        '2026-11-13',
      );
    },
  );

  test('stores and updates a local prayer record', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.closeDatabase);

    final id = await database.insertRecord(
      prayer: 'Fajr',
      prayerDay: 'unknown',
      source: 'manual',
      createdAt: DateTime.utc(2026, 11, 13),
    );

    final record = await database.findRecord(
      prayer: 'Fajr',
      prayerDay: 'unknown',
      source: 'manual',
    );
    expect(record?.id, id);
    expect(record?.completed, isFalse);

    await database.setCompleted(
      id,
      true,
      DateTime.utc(2026, 11, 14),
      planDay: '2026-11-13',
    );
    final completed = await database.getAllRecords();
    expect(completed.single.completed, isTrue);
    expect(completed.single.completedAt?.toUtc(), DateTime.utc(2026, 11, 14));
    expect(completed.single.planDay, '2026-11-13');
  });

  test('insertRecord supports completed and completedAt directly', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.closeDatabase);

    final completedAt = DateTime.utc(2026, 11, 15, 12);
    final id = await database.insertRecord(
      prayer: 'Dhuhr',
      prayerDay: '2026-11-15',
      source: 'current',
      createdAt: completedAt,
      completed: true,
      completedAt: completedAt,
    );

    final record = await database.findRecord(
      prayer: 'Dhuhr',
      prayerDay: '2026-11-15',
      source: 'current',
    );
    expect(record?.id, id);
    expect(record?.completed, isTrue);
    expect(record?.completedAt?.toUtc(), completedAt);
  });

  test('findRecord does not throw when multiple matching rows exist', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.closeDatabase);

    await database.insertRecord(
      prayer: 'Asr',
      prayerDay: 'unknown',
      source: 'manual',
      createdAt: DateTime.utc(2026, 11, 16),
    );
    await database.insertRecord(
      prayer: 'Asr',
      prayerDay: 'unknown',
      source: 'manual',
      createdAt: DateTime.utc(2026, 11, 17),
    );

    // Should return the first matching record instead of throwing StateError
    final record = await database.findRecord(
      prayer: 'Asr',
      prayerDay: 'unknown',
      source: 'manual',
    );
    expect(record, isNotNull);
    expect(record?.prayer, 'Asr');
  });

  test('getSetting and setSetting save and retrieve configurations', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.closeDatabase);

    expect(await database.getSetting('settings_mode'), isNull);

    await database.setSetting('settings_mode', 'manual');
    expect(await database.getSetting('settings_mode'), 'manual');

    await database.setSetting('settings_mode', 'automatic');
    expect(await database.getSetting('settings_mode'), 'automatic');
  });

  test('partial unique index prevents duplicate non-manual rows while allowing manual bulk Qada', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.closeDatabase);

    // Multiple manual rows with same (prayer, prayerDay, source) are allowed
    await database.insertRecord(
      prayer: 'Fajr',
      prayerDay: 'unknown',
      source: 'manual',
      createdAt: DateTime.utc(2026, 12, 3),
    );
    await database.insertRecord(
      prayer: 'Fajr',
      prayerDay: 'unknown',
      source: 'manual',
      createdAt: DateTime.utc(2026, 12, 3),
    );

    // Non-manual duplicate (current / automatic) is rejected by unique index
    await database.insertRecord(
      prayer: 'Dhuhr',
      prayerDay: '2026-12-03',
      source: 'current',
      createdAt: DateTime.utc(2026, 12, 3),
    );
    await expectLater(
      database.insertRecord(
        prayer: 'Dhuhr',
        prayerDay: '2026-12-03',
        source: 'current',
        createdAt: DateTime.utc(2026, 12, 3),
      ),
      throwsException,
    );
  });
}
