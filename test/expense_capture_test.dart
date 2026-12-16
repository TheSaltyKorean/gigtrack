import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/app/app.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/providers.dart';
import 'package:gigtrack/features/expenses/receipt_services.dart';
import 'package:gigtrack/features/trips/tracking_permissions.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

class FakePicker implements ReceiptPicker {
  FakePicker(this.path);
  final String? path;
  @override
  Future<String?> pick({required bool camera}) async => path;
}

class FakeReader implements ReceiptReader {
  FakeReader(this.text);
  final String? text; // null = fail
  @override
  Future<String> readText(String imagePath) async =>
      text ?? (throw Exception('unreadable'));
}

class FakeStorage implements ReceiptStorage {
  final saved = <String>[];
  @override
  Future<String> save(String sourcePath) async {
    saved.add(sourcePath);
    return 'receipts/test.jpg';
  }

  @override
  Future<File> resolve(String relativePath) => throw UnimplementedError();
}

const gas = '''
SHELL
12/15/2026
UNLEADED
GALLONS: 10.523
TOTAL \$36.82
''';

void main() {
  Future<AppDatabase> pump(
    WidgetTester tester, {
    required FakeReader reader,
    FakeStorage? storage,
  }) async {
    tester.view.physicalSize = const Size(400, 1400);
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
        overrides: [
          databaseProvider.overrideWithValue(db),
          receiptPickerProvider.overrideWithValue(FakePicker('/tmp/r.jpg')),
          receiptReaderProvider.overrideWithValue(reader),
          receiptStorageProvider.overrideWithValue(storage ?? FakeStorage()),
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
    await tester.tap(find.text('Expenses'));
    await settle(tester);
    return db;
  }

  Future<void> finish(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }

  testWidgets('scan a receipt: fields are pre-filled and saved', (
    tester,
  ) async {
    final storage = FakeStorage();
    final db = await pump(tester, reader: FakeReader(gas), storage: storage);

    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan a receipt'));
    await settle(tester);

    // Pre-filled from the receipt text.
    expect(find.widgetWithText(TextField, '36.82'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Shell'), findsOneWidget);
    expect(find.widgetWithText(TextField, '10.523'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Gas'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Gas'))
          .selected,
      isTrue,
    );
    expect(find.textContaining('could not be read'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);

    expect(find.text('Shell'), findsOneWidget);
    expect(find.text('\$36.82'), findsOneWidget);
    expect(storage.saved, ['/tmp/r.jpg']);
    final row = await tester.runAsync(() => db.select(db.expenses).getSingle());
    expect(row!.amountCents, 3682);
    expect(row.category, 'gas');
    expect(row.receiptPath, 'receipts/test.jpg');
    expect(row.date, DateTime(2026, 12, 15));
    await finish(tester, db);
  });

  testWidgets('an unreadable image falls back to a manual form', (
    tester,
  ) async {
    final db = await pump(tester, reader: FakeReader(null));
    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('From photos or a screenshot'));
    await settle(tester);

    expect(find.textContaining('could not be read'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '12.5');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tolls'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);

    expect(find.text('\$12.50'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('correcting the category teaches the next scan', (tester) async {
    final db = await pump(tester, reader: FakeReader(gas));
    Future<void> scan() async {
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan a receipt'));
      await settle(tester);
    }

    await scan();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Car wash'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);

    await scan();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Car wash'))
          .selected,
      isTrue,
    );
    await finish(tester, db);
  });
}
