import 'package:drift/drift.dart';

import 'database.dart';

class TripRepository {
  TripRepository(this._db);

  final AppDatabase _db;

  Future<Trip?> get(String id) =>
      (_db.select(_db.trips)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Adds a trip the user forgot to record.
  Future<Trip> addManual({
    required DateTime startedAt,
    required Duration duration,
    required double distanceMeters,
    required String purpose,
    String? platform,
    String? phase,
    String? notes,
    String? vehicleId,
  }) => _db
      .into(_db.trips)
      .insertReturning(
        TripsCompanion.insert(
          startedAt: startedAt,
          endedAt: Value(startedAt.add(duration)),
          distanceMeters: Value(distanceMeters),
          purpose: Value(purpose),
          platform: Value(platform),
          phase: Value(phase),
          notes: Value(notes),
          vehicleId: Value(vehicleId),
          isManual: const Value(true),
        ),
      );

  Future<void> classify(
    String id, {
    required String purpose,
    String? platform,
    String? phase,
    String? notes,
    double? distanceMeters,
  }) => (_db.update(_db.trips)..where((t) => t.id.equals(id))).write(
    TripsCompanion(
      purpose: Value(purpose),
      // Platform and phase only apply to business trips.
      platform: Value(purpose == 'business' ? platform : null),
      phase: Value(purpose == 'business' ? phase : null),
      notes: Value(notes),
      distanceMeters: distanceMeters == null
          ? const Value.absent()
          : Value(distanceMeters),
      updatedAt: Value(DateTime.now()),
    ),
  );

  /// Soft delete (tombstone) so the deletion can sync.
  Future<void> delete(String id) {
    final now = DateTime.now();
    return (_db.update(_db.trips)..where((t) => t.id.equals(id))).write(
      TripsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }
}
