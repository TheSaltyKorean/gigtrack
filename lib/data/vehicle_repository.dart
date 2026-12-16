import 'package:drift/drift.dart';

import 'database.dart';

class VehicleRepository {
  VehicleRepository(this._db);

  final AppDatabase _db;

  Stream<List<Vehicle>> watchAll() {
    final q = _db.select(_db.vehicles)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch();
  }

  /// The first vehicle added becomes the default.
  Future<Vehicle> add({
    required String name,
    String? make,
    String? model,
    int? year,
  }) async {
    final hasAny =
        await (_db.select(_db.vehicles)
              ..where((t) => t.deletedAt.isNull())
              ..limit(1))
            .get();
    return _db
        .into(_db.vehicles)
        .insertReturning(
          VehiclesCompanion.insert(
            name: name.trim(),
            make: Value(make),
            model: Value(model),
            year: Value(year),
            isDefault: Value(hasAny.isEmpty),
          ),
        );
  }

  Future<void> update(
    String id, {
    required String name,
    String? make,
    String? model,
    int? year,
  }) => (_db.update(_db.vehicles)..where((t) => t.id.equals(id))).write(
    VehiclesCompanion(
      name: Value(name.trim()),
      make: Value(make),
      model: Value(model),
      year: Value(year),
      updatedAt: Value(DateTime.now()),
    ),
  );

  Future<void> setDefault(String id) => _db.transaction(() async {
    final now = Value(DateTime.now());
    await (_db.update(_db.vehicles)..where((t) => t.id.isNotValue(id))).write(
      VehiclesCompanion(isDefault: const Value(false), updatedAt: now),
    );
    await (_db.update(_db.vehicles)..where((t) => t.id.equals(id))).write(
      VehiclesCompanion(isDefault: const Value(true), updatedAt: now),
    );
  });

  /// Soft delete (tombstone) so the deletion can sync. If the default vehicle
  /// is removed, the oldest remaining one becomes the default.
  Future<void> delete(String id) => _db.transaction(() async {
    final now = DateTime.now();
    final v = await (_db.select(
      _db.vehicles,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    await (_db.update(_db.vehicles)..where((t) => t.id.equals(id))).write(
      VehiclesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        isDefault: const Value(false),
      ),
    );
    if (v != null && v.isDefault) {
      final next =
          await (_db.select(_db.vehicles)
                ..where((t) => t.deletedAt.isNull())
                ..orderBy([(t) => OrderingTerm.asc(t.name)])
                ..limit(1))
              .getSingleOrNull();
      if (next != null) await setDefault(next.id);
    }
  });
}
