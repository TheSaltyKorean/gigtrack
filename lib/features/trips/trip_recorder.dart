import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/distance.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import 'address_service.dart';
import 'location_source.dart';

class RecorderState {
  const RecorderState({
    this.tripId,
    this.startedAt,
    this.meters = 0,
    this.error,
  });

  final String? tripId;
  final DateTime? startedAt;
  final double meters;
  final String? error;

  bool get active => tripId != null;
}

/// An unfinished trip whose last point is older than this is closed on
/// restart instead of resumed (the phone was off, or the app was forgotten).
const staleTripAge = Duration(hours: 6);

/// Records a trip: every accepted GPS fix is written to the database as it
/// arrives, so a killed process loses nothing and the trip can be resumed.
class TripRecorder extends Notifier<RecorderState> {
  StreamSubscription<void>? _sub;
  DistanceAccumulator? _acc;

  AppDatabase get _db => ref.read(databaseProvider);

  @override
  RecorderState build() {
    ref.onDispose(() => _sub?.cancel());
    return const RecorderState();
  }

  Future<void> start() async {
    if (state.active) return;
    final vehicles = await ref.read(vehicleRepositoryProvider).watchAll().first;
    final defaultVehicle = vehicles.where((v) => v.isDefault).firstOrNull;
    final now = DateTime.now();
    final trip = await _db
        .into(_db.trips)
        .insertReturning(
          TripsCompanion.insert(
            startedAt: now,
            vehicleId: Value(defaultVehicle?.id),
          ),
        );
    _acc = DistanceAccumulator();
    state = RecorderState(tripId: trip.id, startedAt: now);
    _listen(trip.id);
  }

  Future<void> stop() async {
    final id = state.tripId;
    if (id == null) return;
    await _sub?.cancel();
    _sub = null;
    final now = DateTime.now();
    await (_db.update(_db.trips)..where((t) => t.id.equals(id))).write(
      TripsCompanion(
        endedAt: Value(now),
        distanceMeters: Value(_acc?.totalMeters ?? state.meters),
        updatedAt: Value(now),
      ),
    );
    _acc = null;
    state = const RecorderState();
    // Best effort and never blocks stopping; a later backfill retries.
    unawaited(ref.read(addressServiceProvider).fill(id).catchError((_) {}));
  }

  /// Call once at app start: resumes a trip that was running when the process
  /// died, or closes it if it is stale.
  Future<void> resumeUnfinished() async {
    if (state.active) return;
    final trip =
        await (_db.select(_db.trips)
              ..where((t) => t.endedAt.isNull() & t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
              ..limit(1))
            .getSingleOrNull();
    if (trip == null) return;
    final lastPoint =
        await (_db.select(_db.tripPoints)
              ..where((t) => t.tripId.equals(trip.id))
              ..orderBy([(t) => OrderingTerm.desc(t.recordedAt)])
              ..limit(1))
            .getSingleOrNull();
    final lastSeen = lastPoint?.recordedAt ?? trip.startedAt;
    if (DateTime.now().difference(lastSeen) > staleTripAge) {
      await (_db.update(_db.trips)..where((t) => t.id.equals(trip.id))).write(
        TripsCompanion(
          endedAt: Value(lastSeen),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return;
    }
    _acc = DistanceAccumulator(
      totalMeters: trip.distanceMeters,
      last: lastPoint == null
          ? null
          : GeoSample(
              latitude: lastPoint.latitude,
              longitude: lastPoint.longitude,
              time: lastPoint.recordedAt,
              accuracy: lastPoint.accuracy,
            ),
    );
    state = RecorderState(
      tripId: trip.id,
      startedAt: trip.startedAt,
      meters: trip.distanceMeters,
    );
    _listen(trip.id);
  }

  void _listen(String tripId) {
    // asyncMap handles one sample at a time, so writes stay in order.
    _sub = ref
        .read(locationSourceProvider)
        .positions()
        .asyncMap((s) => _handle(tripId, s))
        .listen(
          (_) {},
          onError: (Object e) => state = RecorderState(
            tripId: state.tripId,
            startedAt: state.startedAt,
            meters: state.meters,
            error: e.toString(),
          ),
        );
  }

  Future<void> _handle(String tripId, GeoSample s) async {
    final acc = _acc;
    if (acc == null || state.tripId != tripId) return;
    final added = acc.add(s);
    if (added == null) return;
    await _db.batch((b) {
      b.insert(
        _db.tripPoints,
        TripPointsCompanion.insert(
          tripId: tripId,
          latitude: s.latitude,
          longitude: s.longitude,
          accuracy: Value(s.accuracy),
          recordedAt: s.time,
        ),
      );
      b.update(
        _db.trips,
        TripsCompanion(
          distanceMeters: Value(acc.totalMeters),
          updatedAt: Value(DateTime.now()),
        ),
        where: (t) => t.id.equals(tripId),
      );
    });
    state = RecorderState(
      tripId: tripId,
      startedAt: state.startedAt,
      meters: acc.totalMeters,
    );
  }
}

final tripRecorderProvider = NotifierProvider<TripRecorder, RecorderState>(
  TripRecorder.new,
);

final tripsProvider = StreamProvider<List<Trip>>((ref) {
  final db = ref.watch(databaseProvider);
  final q = db.select(db.trips)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
    ..limit(100);
  return q.watch();
});
