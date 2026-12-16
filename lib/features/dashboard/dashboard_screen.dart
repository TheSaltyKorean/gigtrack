import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/categories.dart';
import '../../core/money.dart';
import '../../core/summary.dart';
import '../../data/providers.dart';

class PeriodNotifier extends Notifier<Period> {
  @override
  Period build() => Period.month;

  void select(Period p) => state = p;
}

final periodProvider = NotifierProvider<PeriodNotifier, Period>(
  PeriodNotifier.new,
);

final summaryProvider = Provider.autoDispose<AsyncValue<Summary>>((ref) {
  final period = ref.watch(periodProvider);
  final start = periodStart(period, DateTime.now());
  final trips = ref.watch(tripsSinceProvider(start));
  final expenses = ref.watch(expensesSinceProvider(start));
  final rate = ref.watch(mileageRateProvider);
  if (trips.hasError) return AsyncError(trips.error!, trips.stackTrace!);
  if (!trips.hasValue || !expenses.hasValue || !rate.hasValue) {
    return const AsyncLoading();
  }
  return AsyncData(
    summarize(
      trips: trips.value!.map((t) => SummaryTrip(t.distanceMeters, t.purpose)),
      expenses: expenses.value!.map(
        (e) => SummaryExpense(e.amountCents, e.category, e.businessUsePercent),
      ),
      rateCentsPerMile: rate.value!,
    ),
  );
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(periodProvider);
    final summary = ref.watch(summaryProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<Period>(
            segments: const [
              ButtonSegment(value: Period.week, label: Text('Week')),
              ButtonSegment(value: Period.month, label: Text('Month')),
              ButtonSegment(value: Period.year, label: Text('Year')),
            ],
            selected: {period},
            onSelectionChanged: (s) =>
                ref.read(periodProvider.notifier).select(s.first),
          ),
          const SizedBox(height: 16),
          if (summary == null)
            const Center(child: CircularProgressIndicator())
          else
            ..._cards(context, summary),
        ],
      ),
    );
  }

  List<Widget> _cards(BuildContext context, Summary s) {
    final theme = Theme.of(context);
    String mi(double v) => '${v.toStringAsFixed(1)} mi';
    return [
      Card(
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Estimated deduction', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                formatCents(s.totalDeductionCents),
                style: theme.textTheme.displaySmall,
              ),
              const SizedBox(height: 8),
              Text(
                '${formatCents(s.mileageDeductionCents)} mileage '
                '+ ${formatCents(s.otherExpensesCents)} other expenses',
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Card(
        child: Column(
          children: [
            ListTile(
              title: const Text('Business miles'),
              trailing: Text(
                mi(s.businessMiles),
                style: theme.textTheme.titleMedium,
              ),
            ),
            ListTile(
              title: const Text('Personal miles'),
              trailing: Text(mi(s.personalMiles)),
            ),
            if (s.unclassifiedMiles > 0)
              ListTile(
                leading: Icon(
                  Icons.warning_amber_rounded,
                  color: theme.colorScheme.error,
                ),
                title: const Text('Not yet classified'),
                subtitle: const Text('Classify these trips on the Trips tab.'),
                trailing: Text(mi(s.unclassifiedMiles)),
              ),
            ListTile(
              title: const Text('Trips'),
              trailing: Text('${s.tripCount}'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Expenses (business share)',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              if (s.byCategory.isEmpty)
                const Text('No expenses in this period.'),
              for (final c in expenseCategories)
                if (s.byCategory.containsKey(c.key))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text(c.label)),
                        Text(formatCents(s.byCategory[c.key]!)),
                      ],
                    ),
                  ),
              if (s.vehicleCostsCents > 0) ...[
                const Divider(height: 24),
                Text(
                  'Gas, maintenance, insurance, car payments and car washes '
                  '(${formatCents(s.vehicleCostsCents)}) are covered by the '
                  'standard mileage rate and are not added to your deduction.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Estimate only, not tax advice. Check the rules for your situation.',
        style: theme.textTheme.bodySmall,
      ),
    ];
  }
}
