import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/ai_receipt.dart';
import 'package:gigtrack/core/receipt_parser.dart';

Map<String, Object?> reply(String text) => {
  'stop_reason': 'end_turn',
  'content': [
    {'type': 'thinking', 'thinking': ''},
    {'type': 'text', 'text': text},
  ],
};

void main() {
  test('request sends only text, with a cap and the cheap model', () {
    final r = buildAiRequest('x' * 7000);
    expect(r['model'], aiDefaultModel);
    final msgs = r['messages']! as List;
    expect(((msgs.single as Map)['content'] as String).length, 6000);
    expect(r.containsKey('temperature'), isFalse);
  });

  test('parses a clean reply', () {
    final p = parseAiResponse(
      reply(
        '{"vendor":"Shell","date":"2026-03-02","total":41.27,'
        '"gallons":11.5,"category":"gas"}',
      ),
    )!;
    expect(p.amountCents, 4127);
    expect(p.vendor, 'Shell');
    expect(p.date, DateTime(2026, 3, 2));
    expect(p.category, 'gas');
    expect(p.gallons, 11.5);
  });

  test('tolerates prose and code fences around the JSON', () {
    final p = parseAiResponse(
      reply('Here you go:\n```json\n{"vendor":null,"total":9.5}\n```'),
    )!;
    expect(p.amountCents, 950);
    expect(p.vendor, isNull);
  });

  test('rejects junk, refusals and silly totals', () {
    expect(parseAiResponse(reply('no json here')), isNull);
    expect(parseAiResponse({'stop_reason': 'refusal', 'content': []}), isNull);
    expect(parseAiResponse(reply('{"total": -3}'))!.amountCents, isNull);
    expect(parseAiResponse(reply('{"total": 9999999}'))!.amountCents, isNull);
    expect(parseAiResponse({'content': 'oops'}), isNull);
    expect(parseAiResponse(reply('{"category":"other"}'))!.category, isNull);
  });

  test('merge keeps local fields and fills gaps', () {
    const local = ParsedReceipt(vendor: 'Shell', confidence: 0.4);
    const ai = ParsedReceipt(
      vendor: 'SHELL OIL',
      amountCents: 2000,
      category: 'gas',
      confidence: 0.8,
    );
    final m = mergeAi(local, ai);
    expect(m.vendor, 'Shell');
    expect(m.amountCents, 2000);
    expect(m.category, 'gas');
    expect(m.confidence, 0.8);
  });

  test('needsAi when total missing or confidence low', () {
    expect(needsAi(const ParsedReceipt()), isTrue);
    expect(
      needsAi(const ParsedReceipt(amountCents: 100, confidence: 0.5)),
      isTrue,
    );
    expect(
      needsAi(const ParsedReceipt(amountCents: 100, confidence: 0.9)),
      isFalse,
    );
  });
}
