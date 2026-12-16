import 'package:drift/drift.dart';

import '../core/sync_merge.dart';
import 'database.dart';

/// Reads and writes the synced tables as JSON rows, and merges a remote
/// snapshot into the local database (last write wins per row).
///
/// Trip GPS points are not synced: they are large, and a trip's distance and
/// addresses are already stored on the trip itself.
class SyncRepository {
  SyncRepository(this._db);

  final AppDatabase _db;

  static const snapshotVersion = 1;

  /// Parents before children, so foreign keys hold while applying.
  static const tableOrder = ['vehicles', 'trips', 'expenses', 'merchants'];

  Future<List<SyncRow>> _export(String table) async => switch (table) {
    'vehicles' => [
      for (final r in await _db.select(_db.vehicles).get()) r.toJson(),
    ],
    'trips' => [for (final r in await _db.select(_db.trips).get()) r.toJson()],
    'expenses' => [
      for (final r in await _db.select(_db.expenses).get()) r.toJson(),
    ],
    'merchants' => [
      for (final r in await _db.select(_db.merchants).get()) r.toJson(),
    ],
    _ => throw ArgumentError(table),
  };

  Future<Map<String, Object?>> exportSnapshot() async => {
    'version': snapshotVersion,
    'tables': {for (final t in tableOrder) t: await _export(t)},
  };

  Future<void> _apply(String table, SyncRow row) => switch (table) {
    'vehicles' =>
      _db.into(_db.vehicles).insertOnConflictUpdate(Vehicle.fromJson(row)),
    'trips' => _db.into(_db.trips).insertOnConflictUpdate(Trip.fromJson(row)),
    'expenses' =>
      _db.into(_db.expenses).insertOnConflictUpdate(Expense.fromJson(row)),
    'merchants' => _applyMerchant(row),
    _ => throw ArgumentError(table),
  };

  Future<void> _applyMerchant(SyncRow row) async {
    final id = row['id']! as String;
    // Free the unique name for the incoming row if another row holds it.
    final clash =
        await (_db.select(_db.merchants)..where(
              (t) =>
                  t.nameKey.equals(row['nameKey']! as String) &
                  t.id.equals(id).not(),
            ))
            .get();
    for (final c in clash) {
      await (_db.update(_db.merchants)..where((t) => t.id.equals(c.id))).write(
        MerchantsCompanion(nameKey: Value('${c.nameKey}~${c.id}')),
      );
    }
    await _db
        .into(_db.merchants)
        .insertOnConflictUpdate(Merchant.fromJson(row));
  }

  /// Merges [remote] (a snapshot from [exportSnapshot], or null if none
  /// exists yet) into the local database. Returns the merged snapshot to
  /// upload, or null if the remote copy is already up to date.
  Future<Map<String, Object?>?> merge(Map<String, Object?>? remote) {
    return _db.transaction(() async {
      final remoteTables =
          (remote?['tables'] as Map?)?.cast<String, Object?>() ?? const {};
      if (remote != null && remote['version'] != snapshotVersion) {
        throw StateError(
          'Sync file is from a newer app version; update gigtrack.',
        );
      }
      final out = <String, List<SyncRow>>{};
      var upload = remote == null;
      for (final t in tableOrder) {
        final theirs = [
          for (final r in (remoteTables[t] as List? ?? const []))
            (r as Map).cast<String, Object?>(),
        ];
        final m = mergeTable(
          await _export(t),
          theirs,
          uniqueKey: t == 'merchants' ? 'nameKey' : null,
        );
        // Tombstoned rows go first so a unique name is free for the winner.
        final apply = [...m.applyLocally]
          ..sort(
            (a, b) =>
                (a['deletedAt'] == null ? 1 : 0) -
                (b['deletedAt'] == null ? 1 : 0),
          );
        for (final row in apply) {
          await _apply(t, row);
        }
        out[t] = m.merged;
        upload = upload || m.uploadNeeded;
      }
      return upload ? {'version': snapshotVersion, 'tables': out} : null;
    });
  }
}
