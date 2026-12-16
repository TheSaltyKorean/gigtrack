import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/address.dart';

void main() {
  test('joins number, street, city and state', () {
    expect(
      formatAddress(
        streetNumber: '123',
        street: 'Main St',
        locality: 'Springfield',
        state: 'IL',
      ),
      '123 Main St, Springfield, IL',
    );
  });

  test('does not repeat a number already in the street', () {
    expect(
      formatAddress(streetNumber: '123', street: '123 Main St', locality: 'X'),
      '123 Main St, X',
    );
  });

  test('skips blank parts', () {
    expect(
      formatAddress(street: ' ', locality: 'Springfield', state: ''),
      'Springfield',
    );
  });

  test('nothing usable gives null', () {
    expect(formatAddress(), isNull);
    expect(formatAddress(street: '  ', locality: ''), isNull);
  });
}
