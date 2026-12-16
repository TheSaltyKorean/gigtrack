import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/categories.dart';
import '../../core/money.dart';
import '../../core/receipt_parser.dart';
import '../../data/providers.dart';
import 'expense_draft.dart';
import 'receipt_services.dart';

/// Adds an expense (optionally pre-filled from a scanned [draft]) or edits
/// an existing one ([expenseId]).
class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.expenseId, this.draft});

  final String? expenseId;
  final ExpenseDraft? draft;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _amount = TextEditingController();
  final _vendor = TextEditingController();
  final _gallons = TextEditingController();
  final _notes = TextEditingController();
  final _business = TextEditingController(text: '100');
  DateTime _date = DateTime.now();
  String _category = 'other';
  String? _imagePath; // picked file (new) or resolved saved file (edit)
  bool _loaded = false;
  bool _needsReview = false;

  bool get _isNew => widget.expenseId == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.expenseId;
    if (id != null) {
      final e = await ref.read(expenseRepositoryProvider).get(id);
      if (e != null) {
        _amount.text = centsToField(e.amountCents);
        _vendor.text = e.vendor ?? '';
        _gallons.text = e.gallons?.toString() ?? '';
        _notes.text = e.notes ?? '';
        _business.text = e.businessUsePercent.toStringAsFixed(
          e.businessUsePercent % 1 == 0 ? 0 : 1,
        );
        _date = e.date;
        _category = e.category;
        if (e.receiptPath != null) {
          _imagePath =
              (await ref.read(receiptStorageProvider).resolve(e.receiptPath!))
                  .path;
        }
      }
    } else {
      final d = widget.draft;
      _imagePath = d?.imagePath;
      final r = d?.parsed;
      if (r != null) {
        if (r.amountCents != null) _amount.text = centsToField(r.amountCents!);
        _vendor.text = r.vendor ?? '';
        if (r.gallons != null) _gallons.text = r.gallons.toString();
        _date = r.date ?? _date;
        _category = r.category ?? 'other';
        _needsReview = r.confidence < ReceiptParser.reviewBelow;
      }
      _needsReview = _needsReview || (d?.readFailed ?? false);
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _amount.dispose();
    _vendor.dispose();
    _gallons.dispose();
    _notes.dispose();
    _business.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d != null) setState(() => _date = d);
  }

  String? _clean(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    final cents = parseCents(_amount.text);
    if (cents == null || cents <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter the amount')));
      return;
    }
    final pct = (double.tryParse(_business.text.trim()) ?? 100)
        .clamp(0, 100)
        .toDouble();
    final gallons = _category == 'gas'
        ? double.tryParse(_gallons.text.trim())
        : null;
    final repo = ref.read(expenseRepositoryProvider);
    if (_isNew) {
      final storage = ref.read(receiptStorageProvider);
      final saved = _imagePath == null ? null : await storage.save(_imagePath!);
      final vehicles = ref.read(vehiclesProvider).value ?? const [];
      await repo.add(
        date: _date,
        category: _category,
        amountCents: cents,
        vendor: _clean(_vendor),
        notes: _clean(_notes),
        receiptPath: saved,
        gallons: gallons,
        businessUsePercent: pct,
        vehicleId: vehicles.where((v) => v.isDefault).firstOrNull?.id,
      );
    } else {
      await repo.update(
        widget.expenseId!,
        date: _date,
        category: _category,
        amountCents: cents,
        vendor: _clean(_vendor),
        notes: _clean(_notes),
        gallons: gallons,
        businessUsePercent: pct,
      );
    }
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this expense?'),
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
    await ref.read(expenseRepositoryProvider).delete(widget.expenseId!);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'New expense' : 'Edit expense'),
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
                if (_needsReview)
                  Card(
                    color: scheme.tertiaryContainer,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Some fields could not be read with confidence. '
                        'Please check them before saving.',
                      ),
                    ),
                  ),
                if (_imagePath != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        height: 160,
                        child: Image.file(
                          File(_imagePath!),
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(Icons.receipt_long, size: 48),
                          ),
                        ),
                      ),
                    ),
                  ),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    prefixText: '\$ ',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _vendor,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Vendor'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  subtitle: Text(DateFormat('EEE, MMM d, y').format(_date)),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: _pickDate,
                ),
                Text('Category', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in expenseCategories)
                      ChoiceChip(
                        label: Text(c.label),
                        selected: _category == c.key,
                        onSelected: (_) => setState(() => _category = c.key),
                      ),
                  ],
                ),
                if (_category == 'gas') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _gallons,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Gallons'),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _business,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Business use',
                    suffixText: '%',
                  ),
                ),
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
