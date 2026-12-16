import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/mileage.dart';
import '../../data/providers.dart';

const tripPhases = {
  'waiting': 'Waiting for a ride',
  'to_pickup': 'To pickup',
  'with_passenger': 'With passenger',
};

/// Edits an existing trip ([tripId]) or adds a forgotten one (null).
class TripFormScreen extends ConsumerStatefulWidget {
  const TripFormScreen({super.key, this.tripId});

  final String? tripId;

  @override
  ConsumerState<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends ConsumerState<TripFormScreen> {
  final _miles = TextEditingController();
  final _minutes = TextEditingController(text: '20');
  final _notes = TextEditingController();
  String _purpose = 'business';
  String? _platform;
  String? _phase;
  DateTime _start = DateTime.now().subtract(const Duration(minutes: 20));
  bool _loaded = false;

  bool get _isNew => widget.tripId == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.tripId;
    if (id != null) {
      final t = await ref.read(tripRepositoryProvider).get(id);
      if (t != null) {
        _miles.text = metersToMiles(t.distanceMeters).toStringAsFixed(2);
        _notes.text = t.notes ?? '';
        _purpose = t.purpose == 'unclassified' ? 'business' : t.purpose;
        _platform = t.platform;
        _phase = t.phase;
        _start = t.startedAt;
      }
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _miles.dispose();
    _minutes.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (time == null) return;
    setState(
      () => _start = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _save() async {
    final miles = double.tryParse(_miles.text.trim());
    if (miles == null || miles <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter the miles driven')));
      return;
    }
    final meters = miles * metersPerMile;
    final notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    final repo = ref.read(tripRepositoryProvider);
    if (_isNew) {
      final vehicles = ref.read(vehiclesProvider).value ?? const [];
      await repo.addManual(
        startedAt: _start,
        duration: Duration(minutes: int.tryParse(_minutes.text.trim()) ?? 0),
        distanceMeters: meters,
        purpose: _purpose,
        platform: _platform,
        phase: _phase,
        notes: notes,
        vehicleId: vehicles.where((v) => v.isDefault).firstOrNull?.id,
      );
    } else {
      await repo.classify(
        widget.tripId!,
        purpose: _purpose,
        platform: _platform,
        phase: _phase,
        notes: notes,
        distanceMeters: meters,
      );
    }
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this trip?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(tripRepositoryProvider).delete(widget.tripId!);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final platforms = ref.watch(platformsProvider).value ?? const [];
    final business = _purpose == 'business';
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add trip' : 'Edit trip'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Delete',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'business', label: Text('Business')),
                    ButtonSegment(value: 'personal', label: Text('Personal')),
                  ],
                  selected: {_purpose},
                  onSelectionChanged: (s) => setState(() => _purpose = s.first),
                ),
                if (business) ...[
                  const SizedBox(height: 20),
                  Text(
                    'Platform',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in platforms)
                        ChoiceChip(
                          label: Text(p.label),
                          selected: _platform == p.key,
                          onSelected: (on) =>
                              setState(() => _platform = on ? p.key : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Phase', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in tripPhases.entries)
                        ChoiceChip(
                          label: Text(e.value),
                          selected: _phase == e.key,
                          onSelected: (on) =>
                              setState(() => _phase = on ? e.key : null),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                TextField(
                  controller: _miles,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Miles'),
                ),
                if (_isNew) ...[
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Started'),
                    subtitle: Text(
                      DateFormat('EEE, MMM d · h:mm a').format(_start),
                    ),
                    trailing: const Icon(Icons.edit_calendar_outlined),
                    onTap: _pickStart,
                  ),
                  TextField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration (minutes)',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _notes,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
    );
  }
}
