import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// A flat folder of named files. In production this is the hidden
/// appDataFolder in the user's own Google Drive; tests use a fake.
abstract class DriveStore {
  Future<Set<String>> names();
  Future<Uint8List?> read(String name);
  Future<void> write(String name, Uint8List bytes);
}

/// Drive v3 REST over plain HTTP, limited to `spaces=appDataFolder`, which
/// the `drive.appdata` scope is the only way into.
class HttpDriveStore implements DriveStore {
  HttpDriveStore(this._token, {http.Client? client})
    : _client = client ?? http.Client();

  final Future<String> Function() _token;
  final http.Client _client;
  Map<String, String>? _ids; // name -> file id

  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3/files';

  Future<Map<String, String>> _headers() async => {
    'authorization': 'Bearer ${await _token()}',
  };

  Never _fail(http.Response r, String what) =>
      throw DriveException('$what failed (${r.statusCode})', r.statusCode);

  Future<Map<String, String>> _list() async {
    final ids = <String, String>{};
    String? page;
    do {
      final uri = Uri.parse(_api).replace(
        queryParameters: {
          'spaces': 'appDataFolder',
          'fields': 'nextPageToken,files(id,name)',
          'pageSize': '1000',
          'pageToken': ?page,
        },
      );
      final r = await _client.get(uri, headers: await _headers());
      if (r.statusCode != 200) _fail(r, 'Listing Drive files');
      final body = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      for (final f in (body['files'] as List? ?? const [])) {
        ids[(f as Map)['name'] as String] = f['id'] as String;
      }
      page = body['nextPageToken'] as String?;
    } while (page != null);
    return ids;
  }

  @override
  Future<Set<String>> names() async => (_ids = await _list()).keys.toSet();

  @override
  Future<Uint8List?> read(String name) async {
    final id = (_ids ??= await _list())[name];
    if (id == null) return null;
    final r = await _client.get(
      Uri.parse('$_api/$id').replace(queryParameters: {'alt': 'media'}),
      headers: await _headers(),
    );
    if (r.statusCode != 200) _fail(r, 'Downloading $name');
    return r.bodyBytes;
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    final ids = _ids ??= await _list();
    final id = ids[name];
    if (id != null) {
      final r = await _client.patch(
        Uri.parse('$_upload/$id')
            .replace(queryParameters: {'uploadType': 'media'}),
        headers: {
          ...await _headers(),
          'content-type': 'application/octet-stream',
        },
        body: bytes,
      );
      if (r.statusCode != 200) _fail(r, 'Updating $name');
      return;
    }
    const boundary = 'gigtrack-boundary-7d1f';
    final meta = jsonEncode({
      'name': name,
      'parents': ['appDataFolder'],
    });
    final body = BytesBuilder()
      ..add(
        utf8.encode(
          '--$boundary\r\ncontent-type: application/json; charset=UTF-8\r\n\r\n'
          '$meta\r\n--$boundary\r\ncontent-type: application/octet-stream\r\n\r\n',
        ),
      )
      ..add(bytes)
      ..add(utf8.encode('\r\n--$boundary--'));
    final r = await _client.post(
      Uri.parse(
        _upload,
      ).replace(queryParameters: {'uploadType': 'multipart', 'fields': 'id'}),
      headers: {
        ...await _headers(),
        'content-type': 'multipart/related; boundary=$boundary',
      },
      body: body.takeBytes(),
    );
    if (r.statusCode != 200) _fail(r, 'Uploading $name');
    ids[name] = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['id'] as String;
  }
}

class DriveException implements Exception {
  DriveException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}
