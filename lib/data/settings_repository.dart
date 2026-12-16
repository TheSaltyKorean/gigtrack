import 'dart:convert';

import '../core/mileage.dart';
import '../core/platforms.dart';
import 'database.dart';

class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  static const _rateKey = 'mileage_rate_cents';
  static const _platformsKey = 'custom_platforms';
  static const _addressKey = 'lookup_addresses';
  static const _aiKey = 'ai_fallback';
  static const _syncKey = 'drive_sync';
  static const _lastSyncKey = 'last_synced';

  Stream<String?> _watch(String key) {
    final q = _db.select(_db.appSettings)..where((t) => t.key.equals(key));
    return q.watchSingleOrNull().map((r) => r?.value);
  }

  Future<void> _set(String key, String value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );

  Stream<double> watchMileageRateCents() =>
      _watch(_rateKey)
          .map((v) => double.tryParse(v ?? '') ?? defaultMileageRateCents);

  Future<void> setMileageRateCents(double cents) =>
      _set(_rateKey, cents.toString());

  Future<String?> _read(String key) async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  static List<Platform> _custom(String? json) => json == null
      ? <Platform>[]
      : (jsonDecode(json) as List)
            .map((e) => Platform.fromJson(e as Map<String, dynamic>))
            .toList();

  /// Built-in platforms followed by the user's custom ones.
  Stream<List<Platform>> watchPlatforms() =>
      _watch(_platformsKey).map((v) => [...defaultPlatforms, ..._custom(v)]);

  Future<void> _saveCustom(List<Platform> list) =>
      _set(_platformsKey, jsonEncode(list.map((p) => p.toJson()).toList()));

  /// Returns false if the name is empty or already used.
  Future<bool> addPlatform(String label) async {
    final name = label.trim();
    final key = platformKey(name);
    if (key.isEmpty) return false;
    final custom = _custom(await _read(_platformsKey));
    if ([...defaultPlatforms, ...custom].any((p) => p.key == key)) {
      return false;
    }
    await _saveCustom([...custom, Platform(key, name)]);
    return true;
  }

  Future<void> removePlatform(String key) async {
    final custom = _custom(await _read(_platformsKey));
    await _saveCustom(custom.where((p) => p.key != key).toList());
  }

  /// Whether finished trips get start and end addresses from the phone's
  /// geocoder. On by default.
  Stream<bool> watchLookupAddresses() =>
      _watch(_addressKey).map((v) => v != 'false');

  Future<bool> lookupAddresses() async => (await _read(_addressKey)) != 'false';

  Future<void> setLookupAddresses(bool on) => _set(_addressKey, on.toString());

  /// Optional AI fallback for receipts the parser can't read. Off by default.
  Stream<bool> watchAiFallback() => _watch(_aiKey).map((v) => v == 'true');

  Future<bool> aiFallback() async => (await _read(_aiKey)) == 'true';

  Future<void> setAiFallback(bool on) => _set(_aiKey, on.toString());

  /// Google Drive sync. Off by default; needs a sign-in.
  Stream<bool> watchSyncEnabled() => _watch(_syncKey).map((v) => v == 'true');

  Future<bool> syncEnabled() async => (await _read(_syncKey)) == 'true';

  Future<void> setSyncEnabled(bool on) => _set(_syncKey, on.toString());

  Stream<DateTime?> watchLastSynced() =>
      _watch(_lastSyncKey).map((v) => v == null ? null : DateTime.tryParse(v));

  Future<void> setLastSynced(DateTime at) =>
      _set(_lastSyncKey, at.toIso8601String());
}
