import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/sync_repository.dart';

AppDatabase mem() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

void main() {
  // Two devices means two databases in one test, on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase a, b;
  setUp(() {
    a = mem();
    b = mem();
  });
  tearDown(() async {
    await a.close();
    await b.close();
  });

  Future<void> trip(AppDatabase db, String id, DateTime at, {String? notes}) =>
      db
          .into(db.trips)
          .insert(
            TripsCompanion.insert(
              id: Value(id),
              startedAt: DateTime(2026, 3, 2, 9),
              notes: Value(notes),
              updatedAt: Value(at),
            ),
          );

  /// Sync [x] against a "drive" snapshot, returning the new snapshot.
  Future<Map<String, Object?>?> sync(
    AppDatabase x,
    Map<String, Object?>? drive,
  ) async => await SyncRepository(x).merge(drive) ?? drive;

  test('two devices converge through a shared snapshot', () async {
    await trip(a, 't1', DateTime(2026, 3, 2, 10), notes: 'from a');
    await trip(b, 't2', DateTime(2026, 3, 2, 10), notes: 'from b');

    var drive = await sync(a, null);
    drive = await sync(b, drive);
    drive = await sync(a, drive);

    for (final db in [a, b]) {
      final ids = (await db.select(db.trips).get()).map((t) => t.id).toSet();
      expect(ids, {'t1', 't2'});
    }
  });

  test('edits and deletions propagate; a repeat sync is a no-op', () async {
    await trip(a, 't1', DateTime(2026, 3, 2, 10));
    var drive = await sync(a, null);
    drive = await sync(b, drive);

    await (b.update(b.trips)..where((t) => t.id.equals('t1'))).write(
      TripsCompanion(
        notes: const Value('edited'),
        deletedAt: Value(DateTime(2026, 3, 3)),
        updatedAt: Value(DateTime(2026, 3, 3)),
      ),
    );
    drive = await sync(b, drive);
    await sync(a, drive);

    final t = await a.select(a.trips).getSingle();
    expect(t.notes, 'edited');
    expect(t.deletedAt, isNotNull);
    expect(await SyncRepository(a).merge(drive), isNull);
    expect(await SyncRepository(b).merge(drive), isNull);
  });

  test('merchants with the same name created offline do not collide', () async {
    Future<void> merchant(AppDatabase db, String id, int day) => db
        .into(db.merchants)
        .insert(
          MerchantsCompanion.insert(
            id: Value(id),
            nameKey: 'shell',
            category: 'gas',
            updatedAt: Value(DateTime(2026, 3, day)),
          ),
        );
    await merchant(a, 'm-a', 1);
    await merchant(b, 'm-b', 2);

    var drive = await sync(a, null);
    drive = await sync(b, drive);
    drive = await sync(a, drive);

    for (final db in [a, b]) {
      final live = (await db.select(db.merchants).get()).where(
        (m) => m.deletedAt == null,
      );
      expect(live.single.id, 'm-b'); // newest wins
    }
  });

  test('a snapshot from a newer app version is refused', () async {
    expect(
      SyncRepository(a).merge({'version': 99, 'tables': {}}),
      throwsStateError,
    );
  });
}
