import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/features/trips/address_service.dart';

class FakeLookup implements AddressLookup {
  FakeLookup(this.answer);
  String? Function(double lat, double lon) answer;
  final calls = <(double, double)>[];

  @override
  Future<String?> addressFor(double latitude, double longitude) async {
    calls.add((latitude, longitude));
    return answer(latitude, longitude);
  }
}

void main() {
  late AppDatabase db;
  var enabled = true;

  setUp(() {
    enabled = true;
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });
  tearDown(() => db.close());

  AddressService service(FakeLookup l) =>
      AddressService(db, l, () async => enabled);

  Future<Trip> trip({bool finished = true, DateTime? started}) async {
    final t = await db
        .into(db.trips)
        .insertReturning(
          TripsCompanion.insert(
            startedAt:
                started ?? DateTime.now().subtract(const Duration(hours: 1)),
            endedAt: finished ? Value(DateTime.now()) : const Value.absent(),
          ),
        );
    final base = DateTime.now().subtract(const Duration(minutes: 50));
    for (var i = 0; i < 3; i++) {
      await db
          .into(db.tripPoints)
          .insert(
            TripPointsCompanion.insert(
              tripId: t.id,
              latitude: i.toDouble(),
              longitude: 0,
              recordedAt: base.add(Duration(minutes: i)),
            ),
          );
    }
    return t;
  }

  Future<Trip> get(String id) =>
      (db.select(db.trips)..where((t) => t.id.equals(id))).getSingle();

  test('start comes from the first point and end from the last', () async {
    final t = await trip();
    final lookup = FakeLookup((lat, _) => 'Place ${lat.toInt()}');
    await service(lookup).fill(t.id);
    final u = await get(t.id);
    expect(u.startAddress, 'Place 0');
    expect(u.endAddress, 'Place 2');
    expect(
      u.updatedAt.isAfter(t.updatedAt) || u.updatedAt == t.updatedAt,
      isTrue,
    );
  });

  test('a failed lookup leaves the field empty so it can be retried', () async {
    final t = await trip();
    final lookup = FakeLookup((lat, _) => lat == 0 ? 'Home' : null);
    await service(lookup).fill(t.id);
    var u = await get(t.id);
    expect(u.startAddress, 'Home');
    expect(u.endAddress, isNull);

    lookup.answer = (_, _) => 'Airport';
    lookup.calls.clear();
    await service(lookup).fill(t.id);
    u = await get(t.id);
    expect(u.endAddress, 'Airport');
    expect(lookup.calls, hasLength(1)); // only the missing end was looked up
  });

  test('never overwrites an address and skips unfinished trips', () async {
    final t = await trip();
    await (db.update(db.trips)..where((x) => x.id.equals(t.id))).write(
      const TripsCompanion(startAddress: Value('Edited by hand')),
    );
    final lookup = FakeLookup((_, _) => 'Looked up');
    await service(lookup).fill(t.id);
    expect((await get(t.id)).startAddress, 'Edited by hand');

    final running = await trip(finished: false);
    await service(lookup).fill(running.id);
    expect((await get(running.id)).endAddress, isNull);
  });

  test('does nothing when turned off', () async {
    enabled = false;
    final t = await trip();
    final lookup = FakeLookup((_, _) => 'X');
    await service(lookup).fill(t.id);
    await service(lookup).backfill();
    expect(lookup.calls, isEmpty);
    expect((await get(t.id)).startAddress, isNull);
  });

  test('backfill fills recent trips only', () async {
    final recent = await trip();
    final old = await trip(
      started: DateTime.now().subtract(const Duration(days: 90)),
    );
    final lookup = FakeLookup((_, _) => 'Somewhere');
    await service(lookup).backfill();
    expect((await get(recent.id)).endAddress, 'Somewhere');
    expect((await get(old.id)).endAddress, isNull);
  });

  test('a trip with no points is left alone', () async {
    final t = await db
        .into(db.trips)
        .insertReturning(
          TripsCompanion.insert(
            startedAt: DateTime.now().subtract(const Duration(hours: 1)),
            endedAt: Value(DateTime.now()),
          ),
        );
    final lookup = FakeLookup((_, _) => 'X');
    await service(lookup).fill(t.id);
    expect(lookup.calls, isEmpty);
  });
}
