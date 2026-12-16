import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/mileage.dart';
import 'package:gigtrack/core/summary.dart';

double miles(double m) => m * metersPerMile;

void main() {
  group('periodStart', () {
    final wed = DateTime(2026, 12, 16, 14, 30); // a Wednesday

    test('week starts Monday at midnight', () {
      expect(periodStart(Period.week, wed), DateTime(2026, 12, 14));
      expect(
        periodStart(Period.week, DateTime(2026, 12, 14, 8)),
        DateTime(2026, 12, 14),
      );
      expect(
        periodStart(Period.week, DateTime(2026, 12, 20)),
        DateTime(2026, 12, 14),
      ); // Sunday belongs to the week before
    });

    test('month and year', () {
      expect(periodStart(Period.month, wed), DateTime(2026, 12));
      expect(periodStart(Period.year, wed), DateTime(2026));
    });

    test('week can start in the previous month or year', () {
      expect(
        periodStart(Period.week, DateTime(2027, 1, 1)),
        DateTime(2026, 12, 28),
      );
    });
  });

  group('summarize', () {
    test('splits miles by purpose and prices only business miles', () {
      final s = summarize(
        trips: [
          SummaryTrip(miles(100), 'business'),
          SummaryTrip(miles(20), 'personal'),
          SummaryTrip(miles(5), 'unclassified'),
        ],
        expenses: const [],
        rateCentsPerMile: 72.5,
      );
      expect(s.businessMiles, closeTo(100, 1e-9));
      expect(s.personalMiles, closeTo(20, 1e-9));
      expect(s.unclassifiedMiles, closeTo(5, 1e-9));
      expect(s.tripCount, 3);
      expect(s.mileageDeductionCents, 7250);
      expect(s.totalMiles, closeTo(125, 1e-9));
    });

    test('vehicle costs are separate from deductible extras', () {
      final s = summarize(
        trips: [SummaryTrip(miles(10), 'business')],
        expenses: const [
          SummaryExpense(4000, 'gas', 100),
          SummaryExpense(1500, 'car_wash', 100),
          SummaryExpense(250, 'tolls', 100),
          SummaryExpense(800, 'parking', 100),
        ],
        rateCentsPerMile: 70,
      );
      expect(s.vehicleCostsCents, 5500);
      expect(s.otherExpensesCents, 1050);
      expect(s.mileageDeductionCents, 700);
      expect(s.totalDeductionCents, 700 + 1050);
    });

    test('business-use percent scales an expense', () {
      final s = summarize(
        trips: const [],
        expenses: const [SummaryExpense(10000, 'phone', 60)],
        rateCentsPerMile: 70,
      );
      expect(s.otherExpensesCents, 6000);
      expect(s.byCategory['phone'], 6000);
    });

    test('categories add up per key', () {
      final s = summarize(
        trips: const [],
        expenses: const [
          SummaryExpense(1000, 'gas', 100),
          SummaryExpense(2000, 'gas', 100),
        ],
        rateCentsPerMile: 70,
      );
      expect(s.byCategory['gas'], 3000);
    });

    test('empty period', () {
      final s = summarize(
        trips: const [],
        expenses: const [],
        rateCentsPerMile: 70,
      );
      expect(s.totalDeductionCents, 0);
      expect(s.tripCount, 0);
    });
  });
}
