import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../core/ai_receipt.dart';
import '../../core/receipt_parser.dart';
import '../../data/providers.dart';

/// Where the user's own API key lives: Android Keystore-backed storage, never
/// the database, so it is not in sync files or backups.
abstract class AiKeyStore {
  Future<String?> read();
  Future<void> write(String key);
  Future<void> clear();
}

class SecureAiKeyStore implements AiKeyStore {
  const SecureAiKeyStore();
  static const _name = 'anthropic_api_key';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _name);
  @override
  Future<void> write(String key) => _storage.write(key: _name, value: key);
  @override
  Future<void> clear() => _storage.delete(key: _name);
}

/// Optional receipt fallback. Sends only the OCR text, only when the on-device
/// parser is unsure, and only if the user turned it on and gave their own key.
/// Every failure returns the on-device result unchanged.
class AiReceiptService {
  AiReceiptService({
    required this.keys,
    required this.enabled,
    http.Client? client,
    this.model = aiDefaultModel,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client();

  static final endpoint = Uri.parse('https://api.anthropic.com/v1/messages');

  final AiKeyStore keys;
  final Future<bool> Function() enabled;
  final String model;
  final Duration timeout;
  final http.Client _client;

  Future<ParsedReceipt> refine(String text, ParsedReceipt local) async {
    try {
      if (!needsAi(local) || text.trim().isEmpty || !await enabled()) {
        return local;
      }
      final key = (await keys.read())?.trim();
      if (key == null || key.isEmpty) return local;
      final response = await _client
          .post(
            endpoint,
            headers: {
              'content-type': 'application/json',
              'x-api-key': key,
              'anthropic-version': '2026-10-21',
            },
            body: jsonEncode(buildAiRequest(text, model: model)),
          )
          .timeout(timeout);
      if (response.statusCode != 200) return local;
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, Object?>) return local;
      final ai = parseAiResponse(body);
      return ai == null ? local : mergeAi(local, ai);
    } catch (_) {
      return local;
    }
  }
}

final aiKeyStoreProvider = Provider<AiKeyStore>(
  (ref) => const SecureAiKeyStore(),
);

final aiReceiptServiceProvider = Provider<AiReceiptService>((ref) {
  return AiReceiptService(
    keys: ref.watch(aiKeyStoreProvider),
    enabled: ref.watch(settingsRepositoryProvider).aiFallback,
  );
});
