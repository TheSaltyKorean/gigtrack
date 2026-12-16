import 'dart:math' as math;

class GeoSample {
  const GeoSample({
    required this.latitude,
    required this.longitude,
    required this.time,
    this.accuracy,
  });

  final double latitude;
  final double longitude;
  final DateTime time;

  /// Horizontal accuracy radius in meters, if the device reports it.
  final double? accuracy;
}

/// Great-circle distance in meters between two coordinates.
double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371008.8;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Accumulates driven distance from GPS samples, discarding noise:
/// poor-accuracy fixes, impossible jumps, and jitter while stationary.
class DistanceAccumulator {
  DistanceAccumulator({
    this.totalMeters = 0,
    GeoSample? last,
    this.maxAccuracy = 50,
    this.maxSpeed = 60,
    this.minMove = 5,
  }) : _last = last; // ignore: prefer_initializing_formals

  double totalMeters;
  GeoSample? _last;

  /// Fixes less accurate than this (meters) are ignored.
  final double maxAccuracy;

  /// Implied speeds above this (m/s, 60 is about 134 mph) are treated as glitches.
  final double maxSpeed;

  /// Movement under this many meters from the last kept fix is ignored.
  /// The anchor does not move, so slow real movement still accumulates.
  final double minMove;

  /// Returns the meters added if [s] was accepted (0 for the first fix),
  /// or null if it was rejected and should not be stored.
  double? add(GeoSample s) {
    if (s.accuracy != null && s.accuracy! > maxAccuracy) return null;
    final last = _last;
    if (last == null) {
      _last = s;
      return 0;
    }
    final d = haversineMeters(
      last.latitude,
      last.longitude,
      s.latitude,
      s.longitude,
    );
    final dt = s.time.difference(last.time).inMilliseconds / 1000;
    if (dt <= 0) return null;
    if (d / dt > maxSpeed) return null;
    if (d < minMove) return null;
    totalMeters += d;
    _last = s;
    return d;
  }
}
