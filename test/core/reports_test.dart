import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/csv.dart';
import 'package:gigtrack/core/reports.dart';

void main() {
  group('csv', () {
    test('quotes commas, quotes and newlines', () {
      expect(csvCell('plain'), 'plain');
      expect(csvCell('a,b'), '"a,b"');
      expect(csvCell('say "hi"'), '"say ""hi"""');
      expect(csvCell('two\nlines'), '"two\nlines"');
    });

    test('defuses spreadsheet formulas but keeps numbers', () {
      expect(csvCell('=SUM(A1:A9)'), "'=SUM(A1:A9)");
      expect(csvCell('@cmd'), "'@cmd");
      expect(csvCell('+1 555'), "'+1 555");
      expect(csvCell('-5'), '-5');
      expect(csvCell('-12.50'), '-12.50');
      expect(csvCell('-dash text'), "'-dash text");
    });

    test('rows end with CRLF', () {
      expect(
        toCsv([
          ['a', 'b'],
          ['1', '2'],
        ]),
        'a,b\r\n1,2\r\n',
      );
    });
  });

  group('mileage log', () {
    final trip = LogTrip(
      startedAt: DateTime(2026, 12, 15, 9, 5),
      endedAt: DateTime(2026, 12, 15, 9, 40),
      miles: 12.34,
      purpose: 'business',
      vehicle: 'Camry',
      platform: 'Uber',
      phase: 'With passenger',
    );

    test('business purpose names the platform and phase', () {
      expect(trip.purposeText, 'Uber driving (With passenger)');
      expect(
        LogTrip(
          startedAt: DateTime(2026),
          miles: 1,
          purpose: 'business',
        ).purposeText,
        'gig driving',
      );
      expect(
        LogTrip(
          startedAt: DateTime(2026),
          miles: 1,
          purpose: 'personal',
        ).purposeText,
        'Personal',
      );
    });

    test('csv has a header and one row per trip', () {
      final lines = mileageLogCsv([trip]).trim().split('\r\n');
      expect(lines.first, startsWith('Date,Start time,End time,Vehicle'));
      expect(
        lines[1],
        '2026-12-15,09:05,09:40,Camry,,,12.3,business,Uber driving (With passenger)',
      );
    });
  });

  group('expenses', () {
    test('deductible amount applies business use percent', () {
      final e = LogExpense(
        date: DateTime(2026, 12, 1),
        category: 'Phone & data',
        amountCents: 10000,
        businessPercent: 60,
      );
      expect(e.deductibleCents, 6000);
      final lines = expensesCsv([e]).trim().split('\r\n');
      expect(lines[1], '2026-12-01,,Phone & data,100.00,60,60.00,,');
    });

    test('vendor with a comma is quoted', () {
      final e = LogExpense(
        date: DateTime(2026, 12, 1),
        category: 'Gas',
        amountCents: 3682,
        vendor: 'Shell, Main St',
      );
      expect(expensesCsv([e]), contains('"Shell, Main St"'));
    });
  });
}
