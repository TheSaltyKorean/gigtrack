import 'csv.dart';

class LogTrip {
  const LogTrip({
    required this.startedAt,
    required this.miles,
    required this.purpose,
    this.endedAt,
    this.vehicle,
    this.startAddress,
    this.endAddress,
    this.platform,
    this.phase,
    this.notes,
  });

  final DateTime startedAt;
  final DateTime? endedAt;
  final double miles;

  /// 'business' | 'personal' | 'unclassified'
  final String purpose;
  final String? vehicle;
  final String? startAddress;
  final String? endAddress;
  final String? platform; // display label
  final String? phase; // display label
  final String? notes;

  /// What the IRS calls the business purpose of the trip.
  String get purposeText {
    switch (purpose) {
      case 'business':
        final who = platform == null ? 'gig driving' : '$platform driving';
        return [
          if (phase != null) '$who ($phase)' else who,
          ?notes,
        ].join(' - ');
      case 'personal':
        return 'Personal';
      default:
        return 'Not classified';
    }
  }
}

class LogExpense {
  const LogExpense({
    required this.date,
    required this.category,
    required this.amountCents,
    this.vendor,
    this.businessPercent = 100,
    this.notes,
    this.receiptFile,
  });

  final DateTime date;
  final String category; // display label
  final int amountCents;
  final String? vendor;
  final double businessPercent;
  final String? notes;
  final String? receiptFile;

  int get deductibleCents => (amountCents * businessPercent / 100).round();
}

String ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String dollars(int cents) => (cents / 100).toStringAsFixed(2);

String mileageLogCsv(List<LogTrip> trips) => toCsv([
  [
    'Date',
    'Start time',
    'End time',
    'Vehicle',
    'Start address',
    'End address',
    'Miles',
    'Classification',
    'Business purpose',
  ],
  for (final t in trips)
    [
      ymd(t.startedAt),
      hm(t.startedAt),
      t.endedAt == null ? '' : hm(t.endedAt!),
      t.vehicle ?? '',
      t.startAddress ?? '',
      t.endAddress ?? '',
      t.miles.toStringAsFixed(1),
      t.purpose,
      t.purposeText,
    ],
]);

String expensesCsv(List<LogExpense> expenses) => toCsv([
  [
    'Date',
    'Vendor',
    'Category',
    'Amount',
    'Business use %',
    'Deductible amount',
    'Notes',
    'Receipt file',
  ],
  for (final e in expenses)
    [
      ymd(e.date),
      e.vendor ?? '',
      e.category,
      dollars(e.amountCents),
      e.businessPercent.toStringAsFixed(e.businessPercent % 1 == 0 ? 0 : 1),
      dollars(e.deductibleCents),
      e.notes ?? '',
      e.receiptFile ?? '',
    ],
]);
