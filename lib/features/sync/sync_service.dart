import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/receipt_sync.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/sync_repository.dart';
import '../expenses/receipt_services.dart';
import 'drive_auth.dart';
import 'drive_store.dart';

const syncFileName = 'gigtrack-sync.json';

class SyncResult {
  const SyncResult({this.uploaded = 0, this.downloaded = 0});
  final int uploaded;
  final int downloaded;
}

/// Merges the local database with the snapshot in Drive, then copies receipt
/// images both ways. Safe to run any time and as often as you like.
class SyncService {
  SyncService({required this.db, required this.store, required this.receipts});

  final AppDatabase db;
  final DriveStore store;
  final ReceiptStorage receipts;

  Future<SyncResult> sync() async {
    final repo = SyncRepository(db);
    final bytes = await store.read(syncFileName);
    final remote = bytes == null
        ? null
        : jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    final merged = await repo.merge(remote);
    if (merged != null) {
      await store.write(
        syncFileName,
        Uint8List.fromList(utf8.encode(jsonEncode(merged))),
      );
    }
    return _syncReceipts();
  }

  Future<SyncResult> _syncReceipts() async {
    final rows = await (db.select(
      db.expenses,
    )..where((t) => t.deletedAt.isNull() & t.receiptPath.isNotNull())).get();
    final referenced = [for (final e in rows) e.receiptPath!];
    final local = <String>{};
    for (final path in referenced) {
      if (await (await receipts.resolve(path)).exists()) local.add(path);
    }
    final plan = planReceiptSync(
      referenced: referenced,
      local: local,
      remoteNames: await store.names(),
    );
    for (final path in plan.upload) {
      final file = await receipts.resolve(path);
      await store.write(receiptRemoteName(path), await file.readAsBytes());
    }
    var downloaded = 0;
    for (final path in plan.download) {
      final data = await store.read(receiptRemoteName(path));
      if (data == null) continue;
      final file = await receipts.resolve(path);
      await Directory(p.dirname(file.path)).create(recursive: true);
      await file.writeAsBytes(data);
      downloaded++;
    }
    return SyncResult(uploaded: plan.upload.length, downloaded: downloaded);
  }
}

class SyncStatus {
  const SyncStatus({this.running = false, this.error});
  final bool running;
  final String? error;
}

final driveAuthProvider = Provider<DriveAuth>((ref) => GoogleDriveAuth());

final syncServiceProvider = Provider<SyncService>((ref) {
  final auth = ref.watch(driveAuthProvider);
  return SyncService(
    db: ref.watch(databaseProvider),
    store: HttpDriveStore(auth.accessToken),
    receipts: ref.watch(receiptStorageProvider),
  );
});

class SyncController extends Notifier<SyncStatus> {
  @override
  SyncStatus build() => const SyncStatus();

  /// Runs one sync. Never throws: problems land in [SyncStatus.error].
  Future<void> run() async {
    if (state.running) return;
    state = const SyncStatus(running: true);
    try {
      await ref.read(syncServiceProvider).sync();
      await ref.read(settingsRepositoryProvider).setLastSynced(DateTime.now());
      state = const SyncStatus();
    } catch (e) {
      state = SyncStatus(error: _friendly(e));
    }
  }

  String _friendly(Object e) {
    if (e is DriveException) {
      return e.status == 401 || e.status == 403
          ? 'Google rejected the request. Sign out and in again.'
          : e.message;
    }
    if (e is SocketException || e is HttpException) return 'You are offline.';
    if (e is StateError) return e.message;
    return 'Sync failed: $e';
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);
