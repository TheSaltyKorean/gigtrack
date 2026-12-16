import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'export_service.dart';

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  int _year = DateTime.now().year;
  bool _busy = false;

  Future<void> _run(
    Future<String> Function(ExportService s) make,
    String subject,
  ) async {
    setState(() => _busy = true);
    try {
      final path = await make(ref.read(exportServiceProvider));
      await ref.read(fileSharerProvider).share(path, subject: subject);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Export'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Tax year', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (var y = thisYear; y > thisYear - 5; y--)
                ChoiceChip(
                  label: Text('$y'),
                  selected: _year == y,
                  onSelected: (_) => setState(() => _year = y),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.route_outlined),
            title: const Text('Mileage log (CSV)'),
            subtitle: const Text(
              'Every trip with date, miles and business purpose.',
            ),
            enabled: !_busy,
            onTap: () => _run((s) => s.mileageCsv(_year), 'Mileage log $_year'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('Expenses (CSV)'),
            subtitle: const Text('Amounts, categories and deductible share.'),
            enabled: !_busy,
            onTap: () =>
                _run((s) => s.expensesCsvFile(_year), 'Expenses $_year'),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('Full report (PDF)'),
            subtitle: const Text(
              'Summary, business mileage log, expenses and receipt images.',
            ),
            enabled: !_busy,
            onTap: () =>
                _run((s) => s.pdf(_year), 'Mileage and expense report $_year'),
          ),
          const SizedBox(height: 16),
          Text(
            'Address columns are filled when the phone can look them up; trips recorded offline are retried later.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
