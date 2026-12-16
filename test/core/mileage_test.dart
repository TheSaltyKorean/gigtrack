import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/mileage.dart';
import 'package:gigtrack/core/platforms.dart';

void main() {
  test('converts meters to miles', () {
    expect(metersToMiles(1609.344), closeTo(1, 1e-9));
  });

  test('deduction is rounded to whole cents', () {
    // 100 miles at 72.5 cents = $72.50
    expect(deductionCents(100 * metersPerMile, 72.5), 7250);
    expect(deductionCents(0, 72.5), 0);
  });

  test('platform keys are lowercase alphanumeric', () {
    expect(platformKey(' Door Dash! '), 'doordash');
    expect(platformKey('!!!'), '');
  });
}
