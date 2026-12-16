import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/app/app.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/providers.dart';
import 'package:gigtrack/features/trips/tracking_permissions.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('classify a recorded trip and add a manual one', (tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await tester.runAsync(
      () => db
          .into(db.trips)
          .insert(
            TripsCompanion.insert(
              startedAt: DateTime(2026, 12, 15, 9),
              endedAt: Value(DateTime(2026, 12, 15, 9, 30)),
              distanceMeters: const Value(16093.44), // 10 miles
            ),
          ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          trackingPermissionsProvider.overrideWith(
            (ref) async => const TrackingPermissions(
              location: true,
              always: true,
              notifications: true,
              batteryUnrestricted: true,
            ),
          ),
        ],
        child: const GigtrackApp(),
      ),
    );
    await settle(tester);

    // The recorded trip shows as needing classification.
    expect(find.text('10.0 mi'), findsOneWidget);
    expect(find.text('Classify'), findsOneWidget);

    await tester.tap(find.text('10.0 mi'));
    await settle(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Lyft'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'With passenger'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);

    expect(find.text('Classify'), findsNothing);
    expect(find.widgetWithText(Chip, 'Lyft'), findsOneWidget);

    // Forgotten trip, entered by hand.
    await tester.tap(find.text('Add trip'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Miles'), '4.5');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Uber'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);

    expect(find.text('4.5 mi'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Uber'), findsOneWidget);
    expect(find.textContaining('manual'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
}
