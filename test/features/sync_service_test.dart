import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/features/expenses/receipt_services.dart';
import 'package:gigtrack/features/sync/drive_store.dart';
import 'package:gigtrack/features/sync/sync_service.dart';

class FakeDrive implements DriveStore {
  final files = <String, Uint8List>{};
  @override
  Future<Set<String>> names() async => files.keys.toSet();
  @override
  Future<Uint8List?> read(String name) async => files[name];
  @override
  Future<void> write(String name, Uint8List bytes) async => files[name] = bytes;
}

class DirStorage implements ReceiptStorage {
  DirStorage(this.root);
  final Directory root;
  @override
  Future<String> save(String sourcePath) async => sourcePath;
  @override
  Future<File> resolve(String relativePath) async =>
      File('${root.path}/$relativePath');
}

AppDatabase mem() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('an expense and its receipt photo reach a second phone', () async {
    final a = mem(), b = mem();
    final dirA = Directory.systemTemp.createTempSync('gt_a');
    final dirB = Directory.systemTemp.createTempSync('gt_b');
    addTearDown(() async {
      await a.close();
      await b.close();
      dirA.deleteSync(recursive: true);
      dirB.deleteSync(recursive: true);
    });
    final drive = FakeDrive();

    Directory('${dirA.path}/receipts').createSync();
    File('${dirA.path}/receipts/r1.jpg').writeAsBytesSync([9, 8, 7]);
    await a
        .into(a.expenses)
        .insert(
          ExpensesCompanion.insert(
            id: const Value('e1'),
            date: DateTime(2026, 3, 3),
            category: 'tolls',
            amountCents: 450,
            receiptPath: const Value('receipts/r1.jpg'),
          ),
        );

    SyncService svc(AppDatabase db, Directory d) =>
        SyncService(db: db, store: drive, receipts: DirStorage(d));

    final first = await svc(a, dirA).sync();
    expect(first.uploaded, 1);
    expect(drive.files.keys, containsAll([syncFileName, 'receipt-r1.jpg']));

    final second = await svc(b, dirB).sync();
    expect(second.downloaded, 1);
    expect((await b.select(b.expenses).getSingle()).amountCents, 450);
    expect(File('${dirB.path}/receipts/r1.jpg').readAsBytesSync(), [9, 8, 7]);

    // Nothing left to do on a repeat.
    final again = await svc(b, dirB).sync();
    expect(again.uploaded + again.downloaded, 0);
  });
}
