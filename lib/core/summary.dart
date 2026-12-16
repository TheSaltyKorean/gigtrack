import 'categories.dart';
import 'mileage.dart';

enum Period { week, month, year }

/// Start of the current week (Monday), month or year, at midnight.
DateTime periodStart(Period period, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  switch (period) {
    case Period.week:
      return today.subtract(Duration(days: today.weekday - DateTime.monday));
    case Period.month:
      return DateTime(now.year, now.month);
    case Period.year:
      return DateTime(now.year);
  }
}

class SummaryTrip {
  const SummaryTrip(this.meters, this.purpose);
  final double meters;

  /// 'business' | 'personal' | 'unclassified'
  final String purpose;
}

class SummaryExpense {
  const SummaryExpense(this.cents, this.category, this.businessPercent);
  final int cents;
  final String category;
  final double businessPercent;
}

class Summary {
  const Summary({
    required this.businessMiles,
    required this.personalMiles,
    required this.unclassifiedMiles,
    required this.tripCount,
    required this.mileageDeductionCents,
    required this.otherExpensesCents,
    required this.vehicleCostsCents,
    required this.byCategory,
  });

  final double businessMiles;
  final double personalMiles;
  final double unclassifiedMiles;
  final int tripCount;

  /// Business miles at the standard rate.
  final int mileageDeductionCents;

  /// Business share of tolls, parking, phone, supplies and the like. These
  /// are deductible on top of the standard mileage rate.
  final int otherExpensesCents;

  /// Business share of gas, maintenance, insurance, car payments and car
  /// washes. Already covered by the standard rate; shown for comparison with
  /// the actual-expense method.
  final int vehicleCostsCents;

  /// Business share per category key.
  final Map<String, int> byCategory;

  /// Mileage deduction plus the expenses that can be added to it.
  int get totalDeductionCents => mileageDeductionCents + otherExpensesCents;

  double get totalMiles => businessMiles + personalMiles + unclassifiedMiles;
}

Summary summarize({
  required Iterable<SummaryTrip> trips,
  required Iterable<SummaryExpense> expenses,
  required double rateCentsPerMile,
}) {
  var business = 0.0, personal = 0.0, unclassified = 0.0, count = 0;
  for (final t in trips) {
    count++;
    switch (t.purpose) {
      case 'business':
        business += t.meters;
      case 'personal':
        personal += t.meters;
      default:
        unclassified += t.meters;
    }
  }
  var other = 0, vehicle = 0;
  final byCategory = <String, int>{};
  for (final e in expenses) {
    final share = (e.cents * e.businessPercent / 100).round();
    byCategory[e.category] = (byCategory[e.category] ?? 0) + share;
    if (isVehicleCost(e.category)) {
      vehicle += share;
    } else {
      other += share;
    }
  }
  return Summary(
    businessMiles: metersToMiles(business),
    personalMiles: metersToMiles(personal),
    unclassifiedMiles: metersToMiles(unclassified),
    tripCount: count,
    mileageDeductionCents: deductionCents(business, rateCentsPerMile),
    otherExpensesCents: other,
    vehicleCostsCents: vehicle,
    byCategory: byCategory,
  );
}
