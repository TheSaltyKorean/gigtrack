import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/categories.dart';
import '../../core/reports.dart';
import '../../core/summary.dart';
import '../../core/trip_labels.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../expenses/receipt_services.dart';
import 'pdf_report.dart';

/// Hands a finished file to the Android share sheet. Faked in tests.
abstract class FileSharer {
  Future<void> share(String path, {String? subject});
}

class SharePlusSharer implements FileSharer {
  const SharePlusSharer();

  @override
  Future<void> share(String path, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], subject: subject),
    );
  }
}

class ExportService {
  ExportService(
    this._db, {
    required this.mileageRateCents,
    required this.platformLabels,
    required this.storage,
    Future<Directory> Function()? outputDir,
  }) : _outputDir = outputDir ?? getTemporaryDirectory;

  final AppDatabase _db;
  final Future<double> Function() mileageRateCents;
  final Future<Map<String, String>> Function() platformLabels;
  final ReceiptStorage storage;
  final Future<Directory> Function() _outputDir;

  Future<List<LogTrip>> _trips(int year) async {
    final vehicles = {
      for (final v in await _db.select(_db.vehicles).get()) v.id: v.name,
    };
    final platforms = await platformLabels();
    final rows =
        await (_db.select(_db.trips)
              ..where(
                (t) =>
                    t.deletedAt.isNull() &
                    t.startedAt.isBiggerOrEqualValue(DateTime(year)) &
                    t.startedAt.isSmallerThanValue(DateTime(year + 1)),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.startedAt)]))
            .get();
    return [
      for (final t in rows)
        LogTrip(
          startedAt: t.startedAt,
          endedAt: t.endedAt,
          miles: t.distanceMeters / 1609.344,
          purpose: t.purpose,
          vehicle: vehicles[t.vehicleId],
          startAddress: t.startAddress,
          endAddress: t.endAddress,
          platform: platforms[t.platform] ?? t.platform,
          phase: tripPhases[t.phase],
          notes: t.notes,
        ),
    ];
  }

  Future<List<Expense>> _expenseRows(int year) =>
      (_db.select(_db.expenses)
            ..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.date.isBiggerOrEqualValue(DateTime(year)) &
                  t.date.isSmallerThanValue(DateTime(year + 1)),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.date)]))
          .get();

  LogExpense _logExpense(Expense e) => LogExpense(
    date: e.date,
    category: categoryLabel(e.category),
    amountCents: e.amountCents,
    vendor: e.vendor,
    businessPercent: e.businessUsePercent,
    notes: e.notes,
    receiptFile: e.receiptPath == null ? null : p.basename(e.receiptPath!),
  );

  Future<String> _write(String name, List<int> bytes) async {
    final dir = await _outputDir();
    if (!await dir.exists()) await dir.create(recursive: true);
    final file = File(p.join(dir.path, name));
    await file.writeAsBytes(bytes);
    return file.path;
  }

  /// UTF-8 with a BOM so Excel reads non-ASCII text correctly.
  List<int> _csvBytes(String csv) => [0xEF, 0xBB, 0xBF, ...utf8.encode(csv)];

  Future<String> mileageCsv(int year) async => _write(
    'gigtrack-mileage-$year.csv',
    _csvBytes(mileageLogCsv(await _trips(year))),
  );

  Future<String> expensesCsvFile(int year) async => _write(
    'gigtrack-expenses-$year.csv',
    _csvBytes(
      expensesCsv((await _expenseRows(year)).map(_logExpense).toList()),
    ),
  );

  Future<String> pdf(int year, {bool includeReceipts = true}) async {
    final trips = await _trips(year);
    final rows = await _expenseRows(year);
    final summary = summarize(
      trips: trips.map((t) => SummaryTrip(t.miles * 1609.344, t.purpose)),
      expenses: rows.map(
        (e) => SummaryExpense(e.amountCents, e.category, e.businessUsePercent),
      ),
      rateCentsPerMile: await mileageRateCents(),
    );
    final receipts = <ReceiptImage>[];
    if (includeReceipts) {
      for (final e in rows) {
        final path = e.receiptPath;
        if (path == null) continue;
        try {
          final file = await storage.resolve(path);
          if (!await file.exists()) continue;
          receipts.add(
            ReceiptImage(
              '${ymd(e.date)}  ${e.vendor ?? categoryLabel(e.category)}  '
              '${(e.amountCents / 100).toStringAsFixed(2)}',
              await file.readAsBytes(),
            ),
          );
        } catch (_) {
          continue;
        }
      }
    }
    final bytes = await buildReportPdf(
      year: year,
      summary: summary,
      trips: trips,
      expenses: rows.map(_logExpense).toList(),
      receipts: receipts,
    );
    return _write('gigtrack-report-$year.pdf', bytes);
  }
}

final fileSharerProvider = Provider<FileSharer>(
  (ref) => const SharePlusSharer(),
);

final exportServiceProvider = Provider<ExportService>((ref) {
  final settings = ref.watch(settingsRepositoryProvider);
  return ExportService(
    ref.watch(databaseProvider),
    mileageRateCents: () => settings.watchMileageRateCents().first,
    platformLabels: () async => {
      for (final pl in await settings.watchPlatforms().first) pl.key: pl.label,
    },
    storage: ref.watch(receiptStorageProvider),
  );
});
