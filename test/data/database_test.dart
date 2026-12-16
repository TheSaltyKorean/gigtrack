import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/data/database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });
  tearDown(() => db.close());

  test('rows get a UUID id, updatedAt and no tombstone by default', () async {
    final v = await db
        .into(db.vehicles)
        .insertReturning(VehiclesCompanion.insert(name: 'Camry'));
    expect(v.id, hasLength(36));
    expect(v.deletedAt, isNull);
    expect(v.updatedAt, isNotNull);
  });

  test('a trip defaults to unclassified with zero distance', () async {
    final t = await db
        .into(db.trips)
        .insertReturning(
          TripsCompanion.insert(startedAt: DateTime(2026, 12, 15, 9)),
        );
    expect(t.purpose, 'unclassified');
    expect(t.distanceMeters, 0);
    expect(t.isManual, isFalse);
  });

  test('expense amounts are stored in cents', () async {
    final e = await db
        .into(db.expenses)
        .insertReturning(
          ExpensesCompanion.insert(
            date: DateTime(2026, 12, 15),
            category: 'gas',
            amountCents: 4231,
          ),
        );
    expect(e.amountCents, 4231);
    expect(e.businessUsePercent, 100);
  });
}
