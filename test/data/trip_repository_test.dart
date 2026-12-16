import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/trip_repository.dart';

void main() {
  late AppDatabase db;
  late TripRepository repo;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = TripRepository(db);
  });
  tearDown(() => db.close());

  Future<Trip> recorded() => db
      .into(db.trips)
      .insertReturning(
        TripsCompanion.insert(startedAt: DateTime(2026, 12, 15, 9)),
      );

  test(
    'classify sets purpose, platform and phase for a business trip',
    () async {
      final t = await recorded();
      await repo.classify(
        t.id,
        purpose: 'business',
        platform: 'uber',
        phase: 'with_passenger',
      );
      final u = (await repo.get(t.id))!;
      expect(u.purpose, 'business');
      expect(u.platform, 'uber');
      expect(u.phase, 'with_passenger');
      expect(
        u.updatedAt.isAfter(t.updatedAt) || u.updatedAt == t.updatedAt,
        isTrue,
      );
    },
  );

  test('personal trips drop platform and phase', () async {
    final t = await recorded();
    await repo.classify(
      t.id,
      purpose: 'business',
      platform: 'lyft',
      phase: 'waiting',
    );
    await repo.classify(t.id, purpose: 'personal', platform: 'lyft');
    final u = (await repo.get(t.id))!;
    expect(u.purpose, 'personal');
    expect(u.platform, isNull);
    expect(u.phase, isNull);
  });

  test(
    'classify can correct the distance and leaves it alone otherwise',
    () async {
      final t = await recorded();
      await repo.classify(t.id, purpose: 'business', distanceMeters: 5000);
      expect((await repo.get(t.id))!.distanceMeters, 5000);
      await repo.classify(t.id, purpose: 'personal');
      expect((await repo.get(t.id))!.distanceMeters, 5000);
    },
  );

  test('addManual creates a finished manual trip', () async {
    final start = DateTime(2026, 12, 14, 18);
    final t = await repo.addManual(
      startedAt: start,
      duration: const Duration(minutes: 25),
      distanceMeters: 8046.72,
      purpose: 'business',
      platform: 'favor',
    );
    expect(t.isManual, isTrue);
    expect(t.endedAt, start.add(const Duration(minutes: 25)));
    expect(t.platform, 'favor');
  });

  test('delete tombstones the trip', () async {
    final t = await recorded();
    await repo.delete(t.id);
    expect((await repo.get(t.id))!.deletedAt, isNotNull);
  });
}
