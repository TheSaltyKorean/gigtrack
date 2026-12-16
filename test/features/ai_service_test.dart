import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/receipt_parser.dart';
import 'package:gigtrack/features/expenses/ai_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemKeys implements AiKeyStore {
  MemKeys([this.key]);
  String? key;
  @override
  Future<String?> read() async => key;
  @override
  Future<void> write(String k) async => key = k;
  @override
  Future<void> clear() async => key = null;
}

const unsure = ParsedReceipt(vendor: 'Shell', confidence: 0.3);

void main() {
  late List<http.Request> sent;

  AiReceiptService svc(
    http.Response Function(http.Request) handler, {
    String? key = 'sk-test',
    bool on = true,
  }) {
    sent = [];
    return AiReceiptService(
      keys: MemKeys(key),
      enabled: () async => on,
      client: MockClient((r) async {
        sent.add(r);
        return handler(r);
      }),
    );
  }

  http.Response ok() => http.Response(
    jsonEncode({
      'stop_reason': 'end_turn',
      'content': [
        {
          'type': 'text',
          'text': '{"vendor":"X","total":12.5,"category":"gas"}',
        },
      ],
    }),
    200,
  );

  test('fills the gaps and sends only text with the key', () async {
    final out = await svc((_) => ok()).refine('SHELL ...', unsure);
    expect(out.amountCents, 1250);
    expect(out.vendor, 'Shell'); // local value wins
    expect(sent.single.headers['x-api-key'], 'sk-test');
    final body = jsonDecode(sent.single.body) as Map;
    expect(body['messages'], [
      {'role': 'user', 'content': 'SHELL ...'},
    ]);
  });

  test('no call when off, no key, or the local parse is confident', () async {
    await svc((_) => ok(), on: false).refine('t', unsure);
    await svc((_) => ok(), key: null).refine('t', unsure);
    await svc((_) => ok())
        .refine('t', const ParsedReceipt(amountCents: 100, confidence: 0.95));
    expect(sent, isEmpty);
  });

  test('errors and junk keep the on-device result', () async {
    expect(
      await svc((_) => http.Response('no', 401)).refine('t', unsure),
      same(unsure),
    );
    expect(
      await svc((_) => http.Response('not json', 200)).refine('t', unsure),
      same(unsure),
    );
    final boom = AiReceiptService(
      keys: MemKeys('k'),
      enabled: () async => true,
      client: MockClient((_) async => throw Exception('offline')),
    );
    expect(await boom.refine('t', unsure), same(unsure));
  });
}
