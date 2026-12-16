import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/providers.dart';

class VehiclesSection extends ConsumerWidget {
  const VehiclesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    final repo = ref.read(vehicleRepositoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Vehicles',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: () => _edit(context, repo, null),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
            ],
          ),
        ),
        if (vehicles.isEmpty)
          const ListTile(
            title: Text('No vehicles yet'),
            subtitle: Text('Add the car you drive for gig work.'),
          ),
        for (final v in vehicles)
          ListTile(
            leading: Icon(
              v.isDefault ? Icons.star : Icons.directions_car_outlined,
            ),
            title: Text(v.name),
            subtitle: Text(
              [
                if (v.year != null) '${v.year}',
                if (v.make?.isNotEmpty ?? false) v.make!,
                if (v.model?.isNotEmpty ?? false) v.model!,
                if (v.isDefault) 'default',
              ].join(' · '),
            ),
            onTap: () => _edit(context, repo, v),
            trailing: PopupMenuButton<String>(
              onSelected: (a) {
                if (a == 'default') repo.setDefault(v.id);
                if (a == 'delete') repo.delete(v.id);
              },
              itemBuilder: (_) => [
                if (!v.isDefault)
                  const PopupMenuItem(
                    value: 'default',
                    child: Text('Make default'),
                  ),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    dynamic repo,
    Vehicle? existing,
  ) async {
    final name = TextEditingController(text: existing?.name);
    final make = TextEditingController(text: existing?.make);
    final model = TextEditingController(text: existing?.model);
    final year = TextEditingController(text: existing?.year?.toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add vehicle' : 'Edit vehicle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextField(
                controller: make,
                decoration: const InputDecoration(labelText: 'Make'),
              ),
              TextField(
                controller: model,
                decoration: const InputDecoration(labelText: 'Model'),
              ),
              TextField(
                controller: year,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Year'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isNotEmpty) Navigator.pop(context, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final y = int.tryParse(year.text.trim());
    if (existing == null) {
      await repo.add(
        name: name.text,
        make: clean(make),
        model: clean(model),
        year: y,
      );
    } else {
      await repo.update(
        existing.id,
        name: name.text,
        make: clean(make),
        model: clean(model),
        year: y,
      );
    }
  }
}
