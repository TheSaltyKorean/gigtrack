import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/categories.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import 'ai_service.dart';
import 'expense_draft.dart';
import 'receipt_services.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  bool _busy = false;

  Future<void> _scan({required bool camera}) async {
    final path = await ref.read(receiptPickerProvider).pick(camera: camera);
    if (path == null || !mounted) return;
    setState(() => _busy = true);
    ExpenseDraft draft;
    try {
      final text = await ref.read(receiptReaderProvider).readText(path);
      final parser = await ref.read(expenseRepositoryProvider).parser();
      var parsed = parser.parse(text);
      // Optional, off by default: asks the user's own AI key only when unsure.
      parsed = await ref.read(aiReceiptServiceProvider).refine(text, parsed);
      draft = ExpenseDraft(imagePath: path, parsed: parsed);
    } catch (_) {
      draft = ExpenseDraft(imagePath: path, readFailed: true);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    // An unreadable image still opens the form, with a banner explaining it.
    context.push('/expenses/new', extra: draft);
  }

  void _chooseSource() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Scan a receipt'),
              onTap: () {
                Navigator.pop(sheet);
                _scan(camera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('From photos or a screenshot'),
              onTap: () {
                Navigator.pop(sheet);
                _scan(camera: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Enter by hand'),
              onTap: () {
                Navigator.pop(sheet);
                context.push('/expenses/new');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expenses = ref.watch(expensesProvider).value ?? const <Expense>[];
    final now = DateTime.now();
    final monthCents = expenses
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .fold<int>(0, (sum, e) => sum + e.amountCents);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _chooseSource,
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: expenses.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No expenses yet. Scan a receipt or take a screenshot of one.',
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                ListTile(
                  title: Text('This month: ${formatCents(monthCents)}'),
                  subtitle: Text('${expenses.length} expenses'),
                ),
                const Divider(height: 1),
                for (final e in expenses)
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Text(e.vendor ?? categoryLabel(e.category)),
                    subtitle: Text(
                      '${DateFormat('MMM d, y').format(e.date)} · ${categoryLabel(e.category)}',
                    ),
                    trailing: Text(
                      formatCents(e.amountCents),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    onTap: () => context.push('/expenses/${e.id}'),
                  ),
              ],
            ),
    );
  }
}
