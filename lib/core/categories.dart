class ExpenseCategory {
  const ExpenseCategory(this.key, this.label, {this.vehicleCost = false});

  final String key;
  final String label;

  /// Costs of running the car. The IRS standard mileage rate already covers
  /// these, so they are not deducted on top of it (tolls and parking are).
  final bool vehicleCost;
}

const expenseCategories = [
  ExpenseCategory('gas', 'Gas', vehicleCost: true),
  ExpenseCategory('car_wash', 'Car wash', vehicleCost: true),
  ExpenseCategory('tolls', 'Tolls'),
  ExpenseCategory('parking', 'Parking'),
  ExpenseCategory('maintenance', 'Maintenance & repairs', vehicleCost: true),
  ExpenseCategory('insurance', 'Insurance', vehicleCost: true),
  ExpenseCategory('phone', 'Phone & data'),
  ExpenseCategory('car_payment', 'Car payment / lease', vehicleCost: true),
  ExpenseCategory('supplies', 'Phone mounts, chargers, supplies'),
  ExpenseCategory('rider_amenities', 'Water & snacks for riders'),
  ExpenseCategory('other', 'Other'),
];

String categoryLabel(String key) => expenseCategories
    .firstWhere(
      (c) => c.key == key,
      orElse: () => const ExpenseCategory('other', 'Other'),
    )
    .label;

bool isVehicleCost(String key) => expenseCategories
    .firstWhere(
      (c) => c.key == key,
      orElse: () => const ExpenseCategory('other', 'Other'),
    )
    .vehicleCost;
