import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/features/sync/drive_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('lists, reads, creates and updates inside appDataFolder', () async {
    final seen = <String>[];
    final store = HttpDriveStore(
      () async => 'tok',
      client: MockClient((r) async {
        seen.add('${r.method} ${r.url.path} ${r.url.query}');
        expect(r.headers['authorization'], 'Bearer tok');
        if (r.method == 'GET' && r.url.queryParameters['alt'] == 'media') {
          return http.Response('hello', 200);
        }
        if (r.method == 'GET') {
          return http.Response(
            jsonEncode({
              'files': [
                {'id': 'id1', 'name': 'gigtrack-sync.json'},
              ],
            }),
            200,
          );
        }
        if (r.method == 'POST') {
          expect(r.headers['content-type'], startsWith('multipart/related'));
          expect(r.body, contains('"parents":["appDataFolder"]'));
          return http.Response(jsonEncode({'id': 'new1'}), 200);
        }
        return http.Response('{}', 200); // PATCH
      }),
    );

    expect(await store.names(), {'gigtrack-sync.json'});
    expect(utf8.decode((await store.read('gigtrack-sync.json'))!), 'hello');
    expect(await store.read('missing'), isNull);

    await store.write('receipt-a.jpg', Uint8List.fromList([1, 2, 3]));
    await store.write(
      'receipt-a.jpg',
      Uint8List.fromList([4]),
    ); // now an update
    await store.write('gigtrack-sync.json', Uint8List(0)); // existing: update

    expect(seen.where((s) => s.startsWith('POST')), hasLength(1));
    expect(seen.where((s) => s.startsWith('PATCH')), hasLength(2));
    expect(seen.first, contains('spaces=appDataFolder'));
  });

  test('an error status surfaces as a DriveException', () async {
    final store = HttpDriveStore(
      () async => 'tok',
      client: MockClient((_) async => http.Response('no', 403)),
    );
    expect(store.names(), throwsA(isA<DriveException>()));
  });
}
