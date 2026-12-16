import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/app/app.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/providers.dart';
import 'package:gigtrack/features/trips/tracking_permissions.dart';
import 'package:material_ui/material_ui.dart';

/// An app wired to an in-memory database and no platform plugins.
Future<AppDatabase> pumpApp(WidgetTester tester) async {
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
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
  await tester.pumpAndSettle();
  return db;
}

Future<void> disposeApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(db.close);
}

void main() {
  testWidgets('shows bottom navigation on a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = await pumpApp(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No expenses yet'), findsOneWidget);
    await disposeApp(tester, db);
  });

  testWidgets('shows a navigation rail on a wide (unfolded) screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = await pumpApp(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await disposeApp(tester, db);
  });
}
