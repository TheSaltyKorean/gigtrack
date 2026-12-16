import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/distance.dart';

GeoSample at(double lat, double lon, int sec, {double? acc = 5}) => GeoSample(
  latitude: lat,
  longitude: lon,
  time: DateTime(2026, 12, 15, 9).add(Duration(seconds: sec)),
  accuracy: acc,
);

void main() {
  test('haversine: one degree of latitude is about 111.2 km', () {
    expect(haversineMeters(0, 0, 1, 0), closeTo(111195, 100));
    expect(haversineMeters(10, 10, 10, 10), 0);
  });

  test('sums a straight drive', () {
    final acc = DistanceAccumulator();
    // ~11 m per step northward, 1 s apart (~11 m/s, about 25 mph)
    for (var i = 0; i < 11; i++) {
      acc.add(at(i * 0.0001, 0, i));
    }
    expect(acc.totalMeters, closeTo(10 * 11.12, 1));
  });

  test('first fix is accepted with zero distance', () {
    expect(DistanceAccumulator().add(at(0, 0, 0)), 0);
  });

  test('ignores jitter while stationary', () {
    final acc = DistanceAccumulator()..add(at(0, 0, 0));
    for (var i = 1; i < 30; i++) {
      // wobble of about 2 m
      expect(acc.add(at(0.00001 * (i.isEven ? 1 : -1), 0, i)), isNull);
    }
    expect(acc.totalMeters, 0);
  });

  test('slow real movement still accumulates (anchor does not drift)', () {
    final acc = DistanceAccumulator()..add(at(0, 0, 0));
    // 1.5 m steps for 20 s: each below minMove, but the total passes it.
    for (var i = 1; i <= 20; i++) {
      acc.add(at(i * 0.0000135, 0, i));
    }
    expect(acc.totalMeters, greaterThan(20));
  });

  test('rejects poor-accuracy fixes', () {
    final acc = DistanceAccumulator()..add(at(0, 0, 0));
    expect(acc.add(at(0.001, 0, 10, acc: 200)), isNull);
    expect(acc.totalMeters, 0);
  });

  test('rejects an impossible jump', () {
    final acc = DistanceAccumulator()..add(at(0, 0, 0));
    // ~11 km in 1 s
    expect(acc.add(at(0.1, 0, 1)), isNull);
    expect(acc.totalMeters, 0);
  });

  test('rejects out-of-order or duplicate timestamps', () {
    final acc = DistanceAccumulator()..add(at(0, 0, 10));
    expect(acc.add(at(0.001, 0, 10)), isNull);
    expect(acc.add(at(0.001, 0, 5)), isNull);
  });

  test('can resume from a saved total and last fix', () {
    final acc = DistanceAccumulator(totalMeters: 500, last: at(0, 0, 0));
    acc.add(at(0.0002, 0, 2));
    expect(acc.totalMeters, closeTo(522.2, 1));
  });
}
