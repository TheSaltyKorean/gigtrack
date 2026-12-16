import 'package:flutter_test/flutter_test.dart';

/// sqlite runs on real async, which the test's fake clock doesn't advance:
/// pump (starts any I/O), wait in real time, then pump again to rebuild.
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
}
