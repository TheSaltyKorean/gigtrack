import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/sync_merge.dart';

SyncRow row(String id, int at, {int? deleted, String v = 'a'}) => {
  'id': id,
  'updatedAt': at,
  'deletedAt': deleted,
  'v': v,
};

void main() {
  test('rows only on one side are copied across', () {
    final m = mergeTable([row('l', 1)], [row('r', 1)]);
    expect(m.merged.map((r) => r['id']), unorderedEquals(['l', 'r']));
    expect(m.applyLocally.map((r) => r['id']), ['r']);
    expect(m.uploadNeeded, isTrue);
  });

  test('newer update wins in both directions', () {
    final m = mergeTable(
      [row('x', 5, v: 'local'), row('y', 1, v: 'old')],
      [row('x', 3, v: 'remote'), row('y', 9, v: 'new')],
    );
    final byId = {for (final r in m.merged) r['id']: r['v']};
    expect(byId, {'x': 'local', 'y': 'new'});
    expect(m.applyLocally.single['id'], 'y');
    expect(m.uploadNeeded, isTrue);
  });

  test('a newer deletion beats an older edit, and vice versa', () {
    final del = mergeTable([row('x', 2)], [row('x', 5, deleted: 5)]);
    expect(del.applyLocally.single['deletedAt'], 5);
    final edit = mergeTable(
      [row('x', 9, v: 'edited')],
      [row('x', 5, deleted: 5)],
    );
    expect(edit.merged.single['deletedAt'], isNull);
    expect(edit.uploadNeeded, isTrue);
  });

  test('syncing identical data again changes nothing', () {
    final rows = [row('a', 1), row('b', 2, deleted: 2)];
    final m = mergeTable(rows, [...rows]);
    expect(m.applyLocally, isEmpty);
    expect(m.uploadNeeded, isFalse);
  });

  test('a timestamp tie picks the same winner on both devices', () {
    final a = row('x', 4, v: 'a'), b = row('x', 4, v: 'b');
    final one = mergeTable([a], [b]).merged.single;
    final two = mergeTable([b], [a]).merged.single;
    expect(one, two);
    final d = row('x', 4, deleted: 4);
    expect(mergeTable([a], [d]).merged.single['deletedAt'], 4);
    expect(mergeTable([d], [a]).merged.single['deletedAt'], 4);
  });

  test('duplicate unique keys keep the newest and tombstone the rest', () {
    SyncRow m(String id, int at) => {...row(id, at), 'nameKey': 'shell'};
    final r = mergeTable([m('old', 1)], [m('new', 5)], uniqueKey: 'nameKey');
    final live = r.merged.where((x) => x['deletedAt'] == null).toList();
    expect(live.single['id'], 'new');
    final dead = r.merged.firstWhere((x) => x['id'] == 'old');
    expect(dead['deletedAt'], isNotNull);
    expect(r.uploadNeeded, isTrue);
    // Deleted rows don't count as duplicates.
    final again = mergeTable(r.merged, r.merged, uniqueKey: 'nameKey');
    expect(again.uploadNeeded, isFalse);
  });
}
