import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/app/app.dart';
import 'package:gigtrack/core/reports.dart';
import 'package:gigtrack/core/summary.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/providers.dart';
import 'package:gigtrack/features/expenses/receipt_services.dart';
import 'package:gigtrack/features/export/export_service.dart';
import 'package:gigtrack/features/export/pdf_report.dart';
import 'package:gigtrack/features/trips/tracking_permissions.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

class NoStorage implements ReceiptStorage {
  @override
  Future<String> save(String sourcePath) async => sourcePath;
  @override
  Future<File> resolve(String relativePath) async =>
      File('/nonexistent/$relativePath');
}

/// No file I/O: real async I/O never completes inside testWidgets' fake clock.
/// The file-writing logic itself is covered by the plain tests above.
class StubExport extends ExportService {
  StubExport(super.db)
    : super(
        mileageRateCents: () async => 70,
        platformLabels: () async => {},
        storage: NoStorage(),
      );

  @override
  Future<String> mileageCsv(int year) async =>
      '/tmp/gigtrack-mileage-$year.csv';
}

class FakeSharer implements FileSharer {
  final shared = <String>[];
  @override
  Future<void> share(String path, {String? subject}) async => shared.add(path);
}

Future<void> seed(AppDatabase db) async {
  await db.into(db.vehicles).insert(VehiclesCompanion.insert(name: 'Camry'));
  final v = await db.select(db.vehicles).getSingle();
  await db
      .into(db.trips)
      .insert(
        TripsCompanion.insert(
          startedAt: DateTime(2026, 3, 2, 9),
          endedAt: Value(DateTime(2026, 3, 2, 9, 30)),
          distanceMeters: const Value(16093.44), // 10 mi
          purpose: const Value('business'),
          platform: const Value('uber'),
          phase: const Value('with_passenger'),
          vehicleId: Value(v.id),
        ),
      );
  await db
      .into(db.trips)
      .insert(
        TripsCompanion.insert(
          startedAt: DateTime(2025, 12, 31, 23),
          distanceMeters: const Value(1609.344),
          purpose: const Value('business'),
        ),
      ); // previous tax year
  await db
      .into(db.expenses)
      .insert(
        ExpensesCompanion.insert(
          date: DateTime(2026, 3, 3),
          category: 'tolls',
          amountCents: 450,
          vendor: const Value('E-ZPass'),
        ),
      );
}

void main() {
  late AppDatabase db;
  late Directory out;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    out = Directory.systemTemp.createTempSync('gigtrack_export');
  });
  tearDown(() async {
    await db.close();
    out.deleteSync(recursive: true);
  });

  ExportService service() => ExportService(
    db,
    mileageRateCents: () async => 70,
    platformLabels: () async => {'uber': 'Uber'},
    storage: NoStorage(),
    outputDir: () async => out,
  );

  test('mileage csv covers only the chosen tax year', () async {
    await seed(db);
    final path = await service().mileageCsv(2026);
    expect(path.endsWith('gigtrack-mileage-2026.csv'), isTrue);
    final bytes = File(path).readAsBytesSync();
    expect(bytes.take(3), [0xEF, 0xBB, 0xBF]); // BOM for Excel
    final lines = String.fromCharCodes(bytes.skip(3)).trim().split('\r\n');
    expect(lines, hasLength(2)); // header + the one 2026 trip
    expect(
      lines[1],
      '2026-03-02,09:00,09:30,Camry,,,10.0,business,Uber driving (With passenger)',
    );
  });

  test('expenses csv', () async {
    await seed(db);
    final text = File(await service().expensesCsvFile(2026)).readAsStringSync();
    expect(text, contains('2026-03-03,E-ZPass,Tolls,4.50,100,4.50'));
  });

  test('pdf report is a real PDF', () async {
    await seed(db);
    final path = await service().pdf(2026);
    final bytes = File(path).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('an empty year still produces a valid pdf', () async {
    final bytes = File(await service().pdf(2020)).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('pdf tolerates non-latin text and an unreadable image', () async {
    final bytes = await buildReportPdf(
      year: 2026,
      summary: summarize(
        trips: const [],
        expenses: const [],
        rateCentsPerMile: 70,
      ),
      trips: [
        LogTrip(
          startedAt: DateTime(2026, 1, 2),
          miles: 3,
          purpose: 'business',
          notes: '駅 → 空港 ✈',
        ),
      ],
      expenses: const [],
      receipts: [
        ReceiptImage('bad', Uint8List.fromList([1, 2, 3])),
      ],
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('latin1Safe replaces characters the PDF font cannot draw', () {
    expect(latin1Safe('Café ¢ 駅'), 'Café ¢ ?');
  });

  testWidgets('export screen builds a file and opens the share sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sharer = FakeSharer();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          fileSharerProvider.overrideWithValue(sharer),
          exportServiceProvider.overrideWithValue(StubExport(db)),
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
    await tester.tap(find.text('Settings'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Export reports'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Export reports'));
    await settle(tester);
    // Current year is preselected; export the mileage log.
    await tester.tap(find.text('Mileage log (CSV)'));
    await settle(tester);

    expect(sharer.shared, hasLength(1));
    expect(sharer.shared.single, contains('gigtrack-mileage-'));
    await tester.pumpWidget(const SizedBox());
  });
}
