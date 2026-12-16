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
  testWidgets('dashboard totals this month and ignores last year', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 1, 12);
    await tester.runAsync(() async {
      await db
          .into(db.trips)
          .insert(
            TripsCompanion.insert(
              startedAt: thisMonth,
              distanceMeters: const Value(160934.4), // 100 miles
              purpose: const Value('business'),
            ),
          );
      await db
          .into(db.trips)
          .insert(
            TripsCompanion.insert(
              startedAt: thisMonth,
              distanceMeters: const Value(16093.44), // 10 miles
            ),
          );
      await db
          .into(db.trips)
          .insert(
            TripsCompanion.insert(
              startedAt: DateTime(now.year - 1, 6, 1),
              distanceMeters: const Value(1609344), // 1000 miles, last year
              purpose: const Value('business'),
            ),
          );
      await db
          .into(db.expenses)
          .insert(
            ExpensesCompanion.insert(
              date: thisMonth,
              category: 'tolls',
              amountCents: 500,
            ),
          );
      await db
          .into(db.expenses)
          .insert(
            ExpensesCompanion.insert(
              date: thisMonth,
              category: 'gas',
              amountCents: 4000,
            ),
          );
    });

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
    await tester.tap(find.text('Dashboard'));
    await settle(tester);

    // 100 mi x 72.5 cents = $72.50, plus $5.00 tolls.
    expect(find.text('\$77.50'), findsOneWidget);
    expect(find.text('100.0 mi'), findsOneWidget);
    expect(find.text('Not yet classified'), findsOneWidget);
    expect(find.text('10.0 mi'), findsOneWidget);
    expect(find.textContaining('not added to your deduction'), findsOneWidget);

    // The year view includes last year's trip only if it is in this year.
    await tester.tap(find.text('Year'));
    await settle(tester);
    expect(find.text('\$77.50'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
}
