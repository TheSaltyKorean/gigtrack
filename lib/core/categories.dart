class ExpenseCategory {
  const ExpenseCategory(this.key, this.label);

  final String key;
  final String label;
}

const expenseCategories = [
  ExpenseCategory('gas', 'Gas'),
  ExpenseCategory('car_wash', 'Car wash'),
  ExpenseCategory('tolls', 'Tolls'),
  ExpenseCategory('parking', 'Parking'),
  ExpenseCategory('maintenance', 'Maintenance & repairs'),
  ExpenseCategory('insurance', 'Insurance'),
  ExpenseCategory('phone', 'Phone & data'),
  ExpenseCategory('car_payment', 'Car payment / lease'),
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
