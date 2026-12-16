import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';

import '../../core/address.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

/// Turns coordinates into an address. Faked in tests.
abstract class AddressLookup {
  /// Null when the address can't be found right now (offline, no result).
  Future<String?> addressFor(double latitude, double longitude);
}

/// Uses the phone's own geocoder: no API key and no cost. Note the Android
/// system geocoder asks Google's servers, so coordinates leave the phone;
/// this can be switched off in Settings.
class PlatformAddressLookup implements AddressLookup {
  const PlatformAddressLookup();

  @override
  Future<String?> addressFor(double latitude, double longitude) async {
    try {
      final places = await Geocoding().placemarkFromCoordinates(
        latitude,
        longitude,
      );
      if (places.isEmpty) return null;
      final p = places.first;
      return formatAddress(
        streetNumber: p.subThoroughfare,
        street: p.thoroughfare ?? p.street,
        locality: p.locality,
        state: p.administrativeArea,
      );
    } catch (_) {
      return null;
    }
  }
}

class AddressService {
  AddressService(this._db, this._lookup, this._enabled);

  final AppDatabase _db;
  final AddressLookup _lookup;
  final Future<bool> Function() _enabled;

  /// Fills the start and end address of a finished trip from its first and
  /// last recorded points. Leaves a field empty if the lookup fails, so a
  /// later [backfill] can try again.
  Future<void> fill(String tripId) async {
    if (!await _enabled()) return;
    final trip = await (_db.select(
      _db.trips,
    )..where((t) => t.id.equals(tripId))).getSingleOrNull();
    if (trip == null || trip.endedAt == null) return;
    if (trip.startAddress != null && trip.endAddress != null) return;

    Future<TripPoint?> edge(OrderingMode mode) =>
        (_db.select(_db.tripPoints)
              ..where((t) => t.tripId.equals(tripId))
              ..orderBy([
                (t) => OrderingTerm(expression: t.recordedAt, mode: mode),
              ])
              ..limit(1))
            .getSingleOrNull();

    final first = await edge(OrderingMode.asc);
    final last = await edge(OrderingMode.desc);
    final start =
        trip.startAddress ??
        (first == null
            ? null
            : await _lookup.addressFor(first.latitude, first.longitude));
    final end =
        trip.endAddress ??
        (last == null
            ? null
            : await _lookup.addressFor(last.latitude, last.longitude));
    if (start == trip.startAddress && end == trip.endAddress) return;
    await (_db.update(_db.trips)..where((t) => t.id.equals(tripId))).write(
      TripsCompanion(
        startAddress: Value(start),
        endAddress: Value(end),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Retries recent finished trips that still lack an address (they were
  /// recorded offline, or the lookup failed).
  Future<void> backfill({int limit = 20}) async {
    if (!await _enabled()) return;
    final since = DateTime.now().subtract(const Duration(days: 60));
    final trips =
        await (_db.select(_db.trips)
              ..where(
                (t) =>
                    t.deletedAt.isNull() &
                    t.endedAt.isNotNull() &
                    t.startedAt.isBiggerOrEqualValue(since) &
                    (t.startAddress.isNull() | t.endAddress.isNull()),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
              ..limit(limit))
            .get();
    for (final t in trips) {
      await fill(t.id);
    }
  }
}

final addressLookupProvider = Provider<AddressLookup>(
  (ref) => const PlatformAddressLookup(),
);

final addressServiceProvider = Provider<AddressService>((ref) {
  final settings = ref.watch(settingsRepositoryProvider);
  return AddressService(
    ref.watch(databaseProvider),
    ref.watch(addressLookupProvider),
    settings.lookupAddresses,
  );
});
