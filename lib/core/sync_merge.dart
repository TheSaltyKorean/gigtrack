import 'dart:convert';

/// One synced row as plain JSON. Every row has `id`, `updatedAt` (epoch
/// milliseconds) and `deletedAt` (epoch milliseconds or null, a tombstone).
typedef SyncRow = Map<String, Object?>;

class TableMerge {
  const TableMerge({
    required this.merged,
    required this.applyLocally,
    required this.uploadNeeded,
  });

  /// The winning version of every row, local and remote combined.
  final List<SyncRow> merged;

  /// Rows where the remote version won: write these to the local database.
  final List<SyncRow> applyLocally;

  /// The remote copy is missing or older for at least one row.
  final bool uploadNeeded;
}

int _stamp(SyncRow r) => (r['updatedAt'] as num?)?.toInt() ?? 0;

/// True when [remote] should replace [local]. Newest `updatedAt` wins; on a
/// tie a deletion wins, then the lexically larger JSON, so every device picks
/// the same winner and they converge.
bool remoteWins(SyncRow local, SyncRow remote) {
  final a = _stamp(local), b = _stamp(remote);
  if (a != b) return b > a;
  final aDeleted = local['deletedAt'] != null;
  final bDeleted = remote['deletedAt'] != null;
  if (aDeleted != bDeleted) return bDeleted;
  return jsonEncode(remote).compareTo(jsonEncode(local)) > 0;
}

/// Last-write-wins merge of one table, by row id.
///
/// [uniqueKey] names a column that must be unique among live rows (for
/// example a merchant's name). If two live rows share it, the older one is
/// turned into a tombstone so devices that created the same entry offline
/// don't end up with duplicates.
TableMerge mergeTable(
  List<SyncRow> local,
  List<SyncRow> remote, {
  String? uniqueKey,
}) {
  final localById = {for (final r in local) r['id']! as String: r};
  final remoteById = {for (final r in remote) r['id']! as String: r};
  final merged = <String, SyncRow>{};
  final applyLocally = <String>{};
  var upload = false;

  for (final id in {...localById.keys, ...remoteById.keys}) {
    final l = localById[id], r = remoteById[id];
    if (l == null) {
      merged[id] = r!;
      applyLocally.add(id);
    } else if (r == null) {
      merged[id] = l;
      upload = true;
    } else if (remoteWins(l, r)) {
      merged[id] = r;
      applyLocally.add(id);
    } else {
      merged[id] = l;
      if (jsonEncode(l) != jsonEncode(r)) upload = true;
    }
  }

  if (uniqueKey != null) {
    final seen = <Object?, String>{};
    final live = merged.values.where((r) => r['deletedAt'] == null).toList()
      ..sort((a, b) {
        final c = _stamp(b).compareTo(_stamp(a)); // newest first
        return c != 0 ? c : (b['id']! as String).compareTo(a['id']! as String);
      });
    for (final r in live) {
      final key = r[uniqueKey];
      final id = r['id']! as String;
      if (!seen.containsKey(key)) {
        seen[key] = id;
        continue;
      }
      final stamp = _stamp(r) + 1;
      // Rename the key too, so the database's unique index lets the winner in.
      merged[id] = {
        ...r,
        uniqueKey: '$key~$id',
        'deletedAt': stamp,
        'updatedAt': stamp,
      };
      applyLocally.add(id);
      upload = true;
    }
  }

  return TableMerge(
    merged: merged.values.toList(),
    applyLocally: [for (final id in applyLocally) merged[id]!],
    uploadNeeded: upload,
  );
}
