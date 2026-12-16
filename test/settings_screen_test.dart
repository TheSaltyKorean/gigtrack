import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/app/app.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/providers.dart';
import 'package:material_ui/material_ui.dart';

/// sqlite runs on real async, which the test's fake clock doesn't advance:
/// pump (starts any I/O), wait in real time, then pump again to rebuild.
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('add a vehicle and a custom platform from Settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const GigtrackApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await settle(tester);

    expect(find.text('No vehicles yet'), findsOneWidget);
    expect(find.text('72.5¢ per mile (IRS standard)'), findsOneWidget);

    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Camry');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Camry'), findsOneWidget);
    expect(find.text('default'), findsOneWidget);

    await tester.tap(find.widgetWithText(ActionChip, 'Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'DoorDash');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await settle(tester);
    expect(find.widgetWithText(InputChip, 'DoorDash'), findsOneWidget);

    // Unmount so no provider still listens, then close the database.
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
}
