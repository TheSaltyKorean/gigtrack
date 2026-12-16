import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/distance.dart';

/// Where GPS samples come from. Faked in tests.
abstract class LocationSource {
  Stream<GeoSample> positions();
}

class GeolocatorSource implements LocationSource {
  const GeolocatorSource();

  @override
  Stream<GeoSample> positions() {
    final LocationSettings settings =
        defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
            intervalDuration: const Duration(seconds: 3),
            // The foreground service keeps tracking alive with the screen off.
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'gigtrack is recording a trip',
              notificationText: 'Open the app to stop the trip.',
              notificationChannelName: 'Trip recording',
              enableWakeLock: true,
              setOngoing: true,
            ),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          );
    return Geolocator.getPositionStream(locationSettings: settings).map(
      (p) => GeoSample(
        latitude: p.latitude,
        longitude: p.longitude,
        time: p.timestamp,
        accuracy: p.accuracy,
      ),
    );
  }
}

final locationSourceProvider = Provider<LocationSource>(
  (ref) => const GeolocatorSource(),
);
