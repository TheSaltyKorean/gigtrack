import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// What the phone must allow for reliable all-day tracking.
class TrackingPermissions {
  const TrackingPermissions({
    required this.location,
    required this.always,
    required this.notifications,
    required this.batteryUnrestricted,
  });

  final bool location;
  final bool always;
  final bool notifications;
  final bool batteryUnrestricted;

  bool get allGranted =>
      location && always && notifications && batteryUnrestricted;

  static Future<TrackingPermissions> check() async => TrackingPermissions(
    location: await Permission.locationWhenInUse.isGranted,
    always: await Permission.locationAlways.isGranted,
    notifications: await Permission.notification.isGranted,
    batteryUnrestricted: await Permission.ignoreBatteryOptimizations.isGranted,
  );

  /// Android needs these in order: precise location first, then "all the
  /// time" (which sends the user to settings on Android 11+).
  static Future<bool> requestLocation() async =>
      (await Permission.locationWhenInUse.request()).isGranted;

  static Future<void> requestAlways() => Permission.locationAlways.request();

  static Future<void> requestNotifications() =>
      Permission.notification.request();

  static Future<void> requestBatteryUnrestricted() =>
      Permission.ignoreBatteryOptimizations.request();
}

final trackingPermissionsProvider =
    FutureProvider.autoDispose<TrackingPermissions>(
      (ref) => TrackingPermissions.check(),
    );
