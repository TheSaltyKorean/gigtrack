import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/app/app.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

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

    // The list is long now; bring the platform chip above the nav bar.
    await tester.scrollUntilVisible(
      find.widgetWithText(ActionChip, 'Add'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // Past the bottom navigation bar, which still overlaps the viewport edge.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pumpAndSettle();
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
