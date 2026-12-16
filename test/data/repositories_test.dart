import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/mileage.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/settings_repository.dart';
import 'package:gigtrack/data/vehicle_repository.dart';

void main() {
  late AppDatabase db;
  late VehicleRepository vehicles;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    vehicles = VehicleRepository(db);
    settings = SettingsRepository(db);
  });
  tearDown(() => db.close());

  group('vehicles', () {
    test('first vehicle becomes default, second does not', () async {
      final a = await vehicles.add(name: 'Camry');
      final b = await vehicles.add(name: 'Civic');
      expect(a.isDefault, isTrue);
      expect(b.isDefault, isFalse);
    });

    test('setDefault moves the default', () async {
      final a = await vehicles.add(name: 'Camry');
      final b = await vehicles.add(name: 'Civic');
      await vehicles.setDefault(b.id);
      final all = await vehicles.watchAll().first;
      expect(all.firstWhere((v) => v.id == b.id).isDefault, isTrue);
      expect(all.firstWhere((v) => v.id == a.id).isDefault, isFalse);
    });

    test('delete tombstones the row and promotes a new default', () async {
      final a = await vehicles.add(name: 'Camry');
      await vehicles.add(name: 'Civic');
      await vehicles.delete(a.id);
      final all = await vehicles.watchAll().first;
      expect(all.map((v) => v.name), ['Civic']);
      expect(all.single.isDefault, isTrue);
      final raw = await (db.select(
        db.vehicles,
      )..where((t) => t.id.equals(a.id))).getSingle();
      expect(raw.deletedAt, isNotNull);
    });

    test('update changes fields and bumps updatedAt', () async {
      final a = await vehicles.add(name: 'Camry');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await vehicles.update(a.id, name: 'Camry XSE', year: 2022);
      final v = (await vehicles.watchAll().first).single;
      expect(v.name, 'Camry XSE');
      expect(v.year, 2022);
      expect(v.updatedAt.isAfter(a.updatedAt), isTrue);
    });
  });

  group('settings', () {
    test('mileage rate defaults, then persists changes', () async {
      expect(
        await settings.watchMileageRateCents().first,
        defaultMileageRateCents,
      );
      await settings.setMileageRateCents(70);
      expect(await settings.watchMileageRateCents().first, 70);
    });

    test('platforms start with Uber, Lyft, Favor', () async {
      final p = await settings.watchPlatforms().first;
      expect(p.map((e) => e.key), ['uber', 'lyft', 'favor']);
    });

    test('custom platforms can be added once and removed', () async {
      expect(await settings.addPlatform('Door Dash'), isTrue);
      expect(await settings.addPlatform('door dash'), isFalse);
      expect(await settings.addPlatform('Uber'), isFalse);
      expect(await settings.addPlatform('  '), isFalse);
      var p = await settings.watchPlatforms().first;
      expect(p.map((e) => e.key), ['uber', 'lyft', 'favor', 'doordash']);
      await settings.removePlatform('doordash');
      p = await settings.watchPlatforms().first;
      expect(p.length, 3);
    });
  });
}
