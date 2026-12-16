import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'tracking_permissions.dart';

/// Shows what is still missing for reliable all-day tracking, with one-tap
/// grants. Re-checks when the user returns from system settings.
class SetupCard extends ConsumerStatefulWidget {
  const SetupCard({super.key});

  @override
  ConsumerState<SetupCard> createState() => _SetupCardState();
}

class _SetupCardState extends ConsumerState<SetupCard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(trackingPermissionsProvider);
    }
  }

  Future<void> _grant(Future<void> Function() request) async {
    await request();
    ref.invalidate(trackingPermissionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final perms = ref.watch(trackingPermissionsProvider).value;
    if (perms == null || perms.allGranted) return const SizedBox.shrink();
    Widget row(bool ok, String label, Future<void> Function() request) =>
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(ok ? Icons.check_circle : Icons.warning_amber_rounded),
          title: Text(label),
          trailing: ok
              ? null
              : TextButton(
                  onPressed: () => _grant(request),
                  child: const Text('Allow'),
                ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Set up tracking',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Android can stop background apps. Allow these so trips keep '
              'recording with the screen off.',
            ),
            row(
              perms.location,
              'Location',
              TrackingPermissions.requestLocation,
            ),
            row(
              perms.always,
              'Location: allow all the time',
              TrackingPermissions.requestAlways,
            ),
            row(
              perms.notifications,
              'Notifications',
              TrackingPermissions.requestNotifications,
            ),
            row(
              perms.batteryUnrestricted,
              'Battery: unrestricted',
              TrackingPermissions.requestBatteryUnrestricted,
            ),
          ],
        ),
      ),
    );
  }
}
