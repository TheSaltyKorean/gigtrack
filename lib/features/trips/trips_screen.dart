import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/mileage.dart';
import '../../data/database.dart';
import 'setup_card.dart';
import 'tracking_permissions.dart';
import 'trip_recorder.dart';

class TripsScreen extends ConsumerWidget {
  const TripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripsProvider).value ?? const <Trip>[];
    final recorder = ref.watch(tripRecorderProvider);
    // The active trip is shown in the control card, not repeated in the list.
    final past = trips.where((t) => t.id != recorder.tripId).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Trips')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const SetupCard(),
          const _TripControl(),
          const SizedBox(height: 16),
          if (past.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No trips yet. Tap Start to record one.'),
              ),
            ),
          for (final t in past) _TripTile(trip: t),
        ],
      ),
    );
  }
}

class _TripControl extends ConsumerWidget {
  const _TripControl();

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final ok = await TrackingPermissions.requestLocation();
    if (!ok) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permission is required to record trips'),
          ),
        );
      }
      return;
    }
    await ref.read(tripRecorderProvider.notifier).start();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(tripRecorderProvider);
    final theme = Theme.of(context);
    return Card(
      color: r.active ? theme.colorScheme.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (r.active) ...[
              Text(
                '${metersToMiles(r.meters).toStringAsFixed(2)} mi',
                style: theme.textTheme.displayMedium,
              ),
              const SizedBox(height: 4),
              StreamBuilder<int>(
                stream: Stream.periodic(const Duration(seconds: 1), (i) => i),
                builder: (_, _) => Text(
                  _duration(DateTime.now().difference(r.startedAt!)),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (r.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Location problem: ${r.error}',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              height: 72,
              child: r.active
                  ? FilledButton.tonalIcon(
                      onPressed: () =>
                          ref.read(tripRecorderProvider.notifier).stop(),
                      icon: const Icon(Icons.stop),
                      label: const Text('Stop trip'),
                    )
                  : FilledButton.icon(
                      onPressed: () => _start(context, ref),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start trip'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripTile extends StatelessWidget {
  const _TripTile({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final end = trip.endedAt;
    final miles = metersToMiles(trip.distanceMeters);
    return ListTile(
      leading: const Icon(Icons.route_outlined),
      title: Text('${miles.toStringAsFixed(1)} mi'),
      subtitle: Text(
        [
          DateFormat('EEE, MMM d · h:mm a').format(trip.startedAt),
          if (end != null) _duration(end.difference(trip.startedAt)),
          if (trip.purpose != 'unclassified') trip.purpose,
        ].join(' · '),
      ),
    );
  }
}

String _duration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}
