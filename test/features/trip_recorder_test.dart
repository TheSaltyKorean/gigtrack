import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/distance.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/providers.dart';
import 'package:gigtrack/features/trips/address_service.dart';
import 'package:gigtrack/features/trips/location_source.dart';
import 'package:gigtrack/features/trips/trip_recorder.dart';

class NoLookup implements AddressLookup {
  @override
  Future<String?> addressFor(double latitude, double longitude) async => null;
}

class FakeSource implements LocationSource {
  final controller = StreamController<GeoSample>();
  @override
  Stream<GeoSample> positions() => controller.stream;
}

GeoSample at(double lat, int sec, {DateTime? base}) => GeoSample(
  latitude: lat,
  longitude: 0,
  time: (base ?? DateTime.now()).add(Duration(seconds: sec)),
  accuracy: 5,
);

Future<void> waitFor(Future<bool> Function() cond) async {
  for (var i = 0; i < 100; i++) {
    if (await cond()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('condition not met in time');
}

void main() {
  late AppDatabase db;
  late FakeSource source;
  late ProviderContainer container;

  ProviderContainer make() => ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      locationSourceProvider.overrideWithValue(source),
    ],
  );

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    source = FakeSource();
    container = make();
  });
  tearDown(() async {
    container.dispose();
    // Never awaited: close() only completes once the stream has a listener.
    unawaited(source.controller.close());
    await db.close();
  });

  Future<List<TripPoint>> points() => db.select(db.tripPoints).get();

  test('start creates a trip on the default vehicle', () async {
    final v = await container
        .read(vehicleRepositoryProvider)
        .add(name: 'Camry');
    await container.read(tripRecorderProvider.notifier).start();
    final state = container.read(tripRecorderProvider);
    expect(state.active, isTrue);
    final trip = await db.select(db.trips).getSingle();
    expect(trip.id, state.tripId);
    expect(trip.vehicleId, v.id);
    expect(trip.endedAt, isNull);
  });

  test('accepted fixes are saved as they arrive; jitter is not', () async {
    await container.read(tripRecorderProvider.notifier).start();
    final base = DateTime.now();
    source.controller
      ..add(at(0, 0, base: base))
      ..add(at(0.00001, 1, base: base)) // ~1 m: jitter, ignored
      ..add(at(0.0001, 2, base: base)) // ~11 m: kept
      ..add(at(0.0002, 3, base: base)); // ~11 m: kept
    await waitFor(() async => (await points()).length == 3);
    final trip = await db.select(db.trips).getSingle();
    expect(trip.distanceMeters, closeTo(22.2, 0.5));
    expect(container.read(tripRecorderProvider).meters, closeTo(22.2, 0.5));
  });

  test('stop ends the trip and records the final distance', () async {
    final rec = container.read(tripRecorderProvider.notifier);
    await rec.start();
    final base = DateTime.now();
    source.controller
      ..add(at(0, 0, base: base))
      ..add(at(0.0002, 2, base: base));
    await waitFor(() async => (await points()).length == 2);
    await rec.stop();
    final trip = await db.select(db.trips).getSingle();
    expect(trip.endedAt, isNotNull);
    expect(trip.distanceMeters, closeTo(22.2, 0.5));
    expect(container.read(tripRecorderProvider).active, isFalse);
  });

  test(
    'a trip running when the app died is resumed and keeps counting',
    () async {
      final now = DateTime.now();
      final trip = await db
          .into(db.trips)
          .insertReturning(
            TripsCompanion.insert(
              startedAt: now.subtract(const Duration(minutes: 10)),
              distanceMeters: const Value(1000),
            ),
          );
      await db
          .into(db.tripPoints)
          .insert(
            TripPointsCompanion.insert(
              tripId: trip.id,
              latitude: 0,
              longitude: 0,
              recordedAt: now.subtract(const Duration(minutes: 1)),
            ),
          );

      final rec = container.read(tripRecorderProvider.notifier);
      await rec.resumeUnfinished();
      expect(container.read(tripRecorderProvider).tripId, trip.id);
      expect(container.read(tripRecorderProvider).meters, 1000);

      source.controller.add(
        at(0.0002, 0, base: now),
      ); // ~22 m on from last point
      await waitFor(() async => (await points()).length == 2);
      final updated = await db.select(db.trips).getSingle();
      expect(updated.distanceMeters, closeTo(1022.2, 0.5));
    },
  );

  test('a stale unfinished trip is closed, not resumed', () async {
    final old = DateTime.now().subtract(const Duration(hours: 20));
    final trip = await db
        .into(db.trips)
        .insertReturning(TripsCompanion.insert(startedAt: old));
    await container.read(tripRecorderProvider.notifier).resumeUnfinished();
    expect(container.read(tripRecorderProvider).active, isFalse);
    final t = await (db.select(
      db.trips,
    )..where((x) => x.id.equals(trip.id))).getSingle();
    expect(t.endedAt, old);
  });

  test('resume does nothing when there is no unfinished trip', () async {
    await container.read(tripRecorderProvider.notifier).resumeUnfinished();
    expect(container.read(tripRecorderProvider).active, isFalse);
  });
}
