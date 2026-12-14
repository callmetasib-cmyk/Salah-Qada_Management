import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'local_database.g.dart';

class PrayerRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get prayer => text()();
  TextColumn get prayerDay => text()();
  TextColumn get source => text()();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  BoolColumn get dismissed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get planDay => text().nullable()();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [PrayerRecords, AppSettings])
class LocalDatabase extends _$LocalDatabase {
  LocalDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'salah_qada',
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ),
      );

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_prayer_records_unique_day '
          "ON prayer_records (prayer, prayer_day, source) WHERE source != 'manual'",
        );
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          // Deduplicate non-manual rows before adding the partial unique index,
          // preferring completed rows, then lowest id.
          await customStatement(
            'DELETE FROM prayer_records WHERE id NOT IN ('
            'SELECT id FROM ('
            'SELECT id, ROW_NUMBER() OVER ('
            'PARTITION BY prayer, prayer_day, source '
            'ORDER BY completed DESC, id ASC'
            ') AS rn FROM prayer_records WHERE source != \'manual\''
            ') WHERE rn = 1'
            ') AND source != \'manual\'',
          );
          await customStatement(
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_prayer_records_unique_day '
            "ON prayer_records (prayer, prayer_day, source) WHERE source != 'manual'",
          );
        }
        if (from < 3) {
          await m.addColumn(prayerRecords, prayerRecords.planDay);
        }
        if (from < 4) {
          await m.addColumn(prayerRecords, prayerRecords.dismissed);
        }
      },
    );
  }

  Future<List<PrayerRecord>> getAllRecords() => select(prayerRecords).get();

  Future<List<PrayerRecord>> getCompletedRecords() {
    return (select(prayerRecords)
          ..where((row) => row.completed.equals(true))
          ..orderBy([(row) => OrderingTerm.desc(row.completedAt)]))
        .get();
  }

  Future<String?> getSetting(String key) async {
    final setting = await (select(
      appSettings,
    )..where((row) => row.key.equals(key))).getSingleOrNull();
    return setting?.value;
  }

  Future<void> setSetting(String key, String value) {
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(key: key, value: value),
    );
  }

  Future<PrayerRecord?> findRecord({
    required String prayer,
    required String prayerDay,
    required String source,
  }) {
    return (select(prayerRecords)
          ..where(
            (row) =>
                row.prayer.equals(prayer) &
                row.prayerDay.equals(prayerDay) &
                row.source.equals(source),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  Future<int> insertRecord({
    required String prayer,
    required String prayerDay,
    required String source,
    required DateTime createdAt,
    bool completed = false,
    bool dismissed = false,
    DateTime? completedAt,
  }) {
    return into(prayerRecords).insert(
      PrayerRecordsCompanion.insert(
        prayer: prayer,
        prayerDay: prayerDay,
        source: source,
        createdAt: createdAt,
        completed: Value(completed),
        dismissed: Value(dismissed),
        completedAt: Value(completedAt),
      ),
    );
  }

  Future<List<int>> batchInsertRecords(List<PrayerRecordsCompanion> rows) {
    return transaction(() async {
      final ids = <int>[];
      for (final row in rows) {
        final id = await into(prayerRecords).insert(row);
        ids.add(id);
      }
      return ids;
    });
  }

  Future<void> setCompleted(
    int id,
    bool completed,
    DateTime? completedAt, {
    String? planDay,
  }) {
    return (update(prayerRecords)..where((row) => row.id.equals(id))).write(
      PrayerRecordsCompanion(
        completed: Value(completed),
        completedAt: Value(completedAt),
        planDay: Value(planDay),
      ),
    );
  }

  Future<void> setDismissed(int id, bool dismissed) {
    return (update(prayerRecords)..where((row) => row.id.equals(id))).write(
      PrayerRecordsCompanion(dismissed: Value(dismissed)),
    );
  }

  Future<void> deleteRecord(int id) {
    return (delete(prayerRecords)..where((row) => row.id.equals(id))).go();
  }

  Future<void> closeDatabase() => close();
}
