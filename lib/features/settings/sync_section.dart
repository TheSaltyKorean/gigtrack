import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../sync/sync_service.dart';

/// Google Drive sync: sign in, turn on, sync now.
class SyncSection extends ConsumerWidget {
  const SyncSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(driveAuthProvider);
    if (!auth.configured) {
      return const ListTile(
        title: Text('Google Drive sync'),
        subtitle: Text(
          'Not set up in this build. Drive sync needs your own Google OAuth '
          'client; see docs/SYNC_SETUP.md.',
        ),
      );
    }
    final on = ref.watch(syncEnabledProvider).value ?? false;
    final status = ref.watch(syncControllerProvider);
    final last = ref.watch(lastSyncedProvider).value;
    return Column(
      children: [
        SwitchListTile(
          title: const Text('Google Drive sync'),
          subtitle: const Text(
            'Keeps trips, expenses and receipt photos in a hidden folder of '
            'your own Google Drive that only this app can see.',
          ),
          value: on,
          onChanged: (v) => _toggle(context, ref, v),
        ),
        if (on)
          ListTile(
            title: const Text('Sync now'),
            subtitle: Text(
              status.running
                  ? 'Syncing…'
                  : status.error ??
                        (last == null
                            ? 'Never synced'
                            : 'Last synced ${DateFormat.yMMMd().add_jm().format(last)}'),
              style: status.error == null
                  ? null
                  : TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            trailing: status.running
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            onTap: status.running
                ? null
                : () => ref.read(syncControllerProvider.notifier).run(),
          ),
      ],
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool on) async {
    final settings = ref.read(settingsRepositoryProvider);
    final auth = ref.read(driveAuthProvider);
    if (!on) {
      await settings.setSyncEnabled(false);
      try {
        await auth.signOut();
      } catch (_) {}
      return;
    }
    try {
      await auth.signIn();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not sign in to Google: $e')),
        );
      }
      return;
    }
    await settings.setSyncEnabled(true);
    await ref.read(syncControllerProvider.notifier).run();
  }
}
