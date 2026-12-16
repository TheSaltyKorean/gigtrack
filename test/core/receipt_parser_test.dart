import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/money.dart';
import 'package:gigtrack/core/receipt_parser.dart';

ReceiptParser parser({Map<String, String>? learned}) =>
    ReceiptParser(now: () => DateTime(2026, 12, 16), learned: learned);

const gasReceipt = '''
SHELL
1234 MAIN ST
SPRINGFIELD IL 62701
12/15/2026 08:41 AM
PUMP #4
UNLEADED
GALLONS: 10.523
PRICE/GAL: \$3.499
FUEL SALE \$36.82
SUBTOTAL \$36.82
TAX \$0.00
TOTAL \$36.82
VISA ************1234
''';

const carWash = '''
Sparkle Express Car Wash
Dec 14, 2026  6:02 PM
Ultimate Wash   \$14.00
Subtotal \$14.00
Tax \$0.98
Total \$14.98
''';

void main() {
  group('amount', () {
    test('uses TOTAL, not subtotal, tax or fuel line', () {
      expect(parser().parse(gasReceipt).amountCents, 3682);
    });

    test('adds tax: total larger than subtotal', () {
      expect(parser().parse(carWash).amountCents, 1498);
    });

    test('amount on the line after the keyword', () {
      expect(
        parser().parse('Parking Garage\nTOTAL\n\$22.00').amountCents,
        2200,
      );
    });

    test('"amount due" outranks a plain "total"', () {
      const t = 'Store\nTotal \$10.00\nAmount Due \$12.50\n';
      expect(parser().parse(t).amountCents, 1250);
    });

    test('thousands separators', () {
      expect(parser().parse('Total \$1,234.56').amountCents, 123456);
    });

    test('falls back to the largest amount, with lower confidence', () {
      final r = parser().parse('Some Store\n\$4.00\n\$19.99');
      expect(r.amountCents, 1999);
      expect(r.confidence, lessThan(ReceiptParser.reviewBelow));
    });

    test('no amount at all', () {
      expect(parser().parse('hello world').amountCents, isNull);
    });
  });

  group('date', () {
    test('US numeric, text month, ISO and day-first', () {
      expect(parser().parse('12/15/2026').date, DateTime(2026, 12, 15));
      expect(parser().parse('12-15-26').date, DateTime(2026, 12, 15));
      expect(parser().parse('Dec 14, 2026').date, DateTime(2026, 12, 14));
      expect(parser().parse('3 November 2026').date, DateTime(2026, 11, 3));
      expect(parser().parse('2026-12-01').date, DateTime(2026, 12, 1));
      expect(parser().parse('25/11/2026').date, DateTime(2026, 11, 25));
    });

    test('rejects future and implausibly old dates', () {
      expect(parser().parse('01/01/2030').date, isNull);
      expect(parser().parse('01/01/2010').date, isNull);
    });

    test('rejects impossible dates', () {
      expect(parser().parse('02/31/2026').date, isNull);
    });

    test('takes the first valid date on the receipt', () {
      expect(
        parser().parse('12/15/2026 ... valid until 12/31/2026').date,
        DateTime(2026, 12, 15),
      );
    });
  });

  group('vendor and category', () {
    test('known fuel brand, gallons', () {
      final r = parser().parse(gasReceipt);
      expect(r.vendor, 'Shell');
      expect(r.category, 'gas');
      expect(r.gallons, 10.523);
    });

    test('header line becomes the vendor, keywords pick the category', () {
      final r = parser().parse(carWash);
      expect(r.vendor, 'Sparkle Express Car Wash');
      expect(r.category, 'car_wash');
    });

    test('ALL CAPS header is title-cased and addresses are skipped', () {
      final r = parser().parse(
        'WELCOME\n1234 MAIN ST\nJOES GARAGE\nTotal \$5.00',
      );
      expect(r.vendor, 'Joes Garage');
    });

    test('toll and parking keywords', () {
      expect(parser().parse('E-ZPass\nToll \$2.50').category, 'tolls');
      expect(
        parser().parse('City Lot\nParking\nTotal \$8.00').category,
        'parking',
      );
    });

    test('learned vendor category beats built-in rules', () {
      final learned = {vendorKey('Shell'): 'supplies'};
      expect(parser(learned: learned).parse(gasReceipt).category, 'supplies');
    });

    test('gallons imply gas even for an unknown vendor', () {
      final r = parser().parse('Corner Stop\n8.250 GAL\nTotal \$30.00');
      expect(r.category, 'gas');
      expect(r.gallons, 8.25);
    });

    test('unknown receipt has no category', () {
      expect(parser().parse('Acme Widgets\nTotal \$5.00').category, isNull);
    });
  });

  group('confidence', () {
    test('a clean gas receipt is trusted', () {
      expect(
        parser().parse(gasReceipt).confidence,
        greaterThanOrEqualTo(ReceiptParser.reviewBelow),
      );
    });

    test('empty text is not', () {
      expect(parser().parse('').confidence, 0);
    });
  });

  group('money', () {
    test('formatCents', () {
      expect(formatCents(123456), '\$1,234.56');
      expect(formatCents(5), '\$0.05');
      expect(formatCents(-250), '-\$2.50');
    });

    test('parseCents', () {
      expect(parseCents('\$1,234.5'), 123450);
      expect(parseCents('45'), 4500);
      expect(parseCents('abc'), isNull);
      expect(parseCents('1.234'), isNull);
    });

    test('centsToField', () => expect(centsToField(123456), '1234.56'));
  });
}
