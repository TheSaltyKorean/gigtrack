import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../expenses/ai_service.dart';
import 'platforms_section.dart';
import 'sync_section.dart';
import 'vehicles_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rate = ref.watch(mileageRateProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const VehiclesSection(),
          const Divider(),
          ListTile(
            title: const Text('Mileage rate'),
            subtitle: Text(
              rate == null
                  ? '…'
                  : '${rate.toStringAsFixed(rate % 1 == 0 ? 0 : 1)}¢ per mile (IRS standard)',
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editRate(context, ref, rate),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Look up trip addresses'),
            subtitle: const Text(
              'Adds start and end addresses to finished trips and your '
              'mileage log. Uses the phone\'s geocoder, which asks Google '
              'for the address, so coordinates leave the phone.',
            ),
            value: ref.watch(lookupAddressesProvider).value ?? true,
            onChanged: (on) =>
                ref.read(settingsRepositoryProvider).setLookupAddresses(on),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('AI fallback for receipts'),
            subtitle: const Text(
              'Off by default. When the on-device reader is unsure, sends only '
              'the recognized text (never the photo) to Claude, billed to '
              'your own API key. A scan costs a fraction of a cent.',
            ),
            value: ref.watch(aiFallbackProvider).value ?? false,
            onChanged: (on) => _toggleAi(context, ref, on),
          ),
          if (ref.watch(aiFallbackProvider).value ?? false)
            ListTile(
              title: const Text('Change API key'),
              trailing: const Icon(Icons.key_outlined),
              onTap: () => _askKey(context, ref),
            ),
          const Divider(),
          const SyncSection(),
          const Divider(),
          const PlatformsSection(),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: const Text('Export reports'),
            subtitle: const Text(
              'Mileage log, expenses and a PDF for tax time',
            ),
            onTap: () => context.push('/settings/export'),
          ),
        ],
      ),
    );
  }

  Future<void> _editRate(
    BuildContext context,
    WidgetRef ref,
    double? current,
  ) async {
    final controller = TextEditingController(text: current?.toString() ?? '');
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mileage rate'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Cents per mile',
            helperText: 'The IRS rate changes every year.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(controller.text.trim());
              if (v != null && v > 0) Navigator.pop(context, v);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (value != null) {
      await ref.read(settingsRepositoryProvider).setMileageRateCents(value);
    }
  }

  Future<void> _toggleAi(BuildContext context, WidgetRef ref, bool on) async {
    final settings = ref.read(settingsRepositoryProvider);
    if (!on) {
      await settings.setAiFallback(false);
      await ref.read(aiKeyStoreProvider).clear();
      return;
    }
    if (await _askKey(context, ref)) await settings.setAiFallback(true);
  }

  /// Returns true if a key was saved.
  Future<bool> _askKey(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Anthropic API key'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'API key',
            helperText:
                'Stored encrypted on this phone only. Create one at '
                'console.anthropic.com.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = controller.text.trim();
              if (v.isNotEmpty) Navigator.pop(context, v);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (key == null) return false;
    await ref.read(aiKeyStoreProvider).write(key);
    return true;
  }
}
