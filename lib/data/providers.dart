import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/platforms.dart';
import 'database.dart';
import 'expense_repository.dart';
import 'settings_repository.dart';
import 'trip_repository.dart';
import 'vehicle_repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final vehicleRepositoryProvider = Provider(
  (ref) => VehicleRepository(ref.watch(databaseProvider)),
);

final settingsRepositoryProvider = Provider(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

final vehiclesProvider = StreamProvider<List<Vehicle>>(
  (ref) => ref.watch(vehicleRepositoryProvider).watchAll(),
);

final mileageRateProvider = StreamProvider<double>(
  (ref) => ref.watch(settingsRepositoryProvider).watchMileageRateCents(),
);

final platformsProvider = StreamProvider<List<Platform>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchPlatforms(),
);

final tripRepositoryProvider = Provider(
  (ref) => TripRepository(ref.watch(databaseProvider)),
);

final expenseRepositoryProvider = Provider(
  (ref) => ExpenseRepository(ref.watch(databaseProvider)),
);

final expensesProvider = StreamProvider<List<Expense>>(
  (ref) => ref.watch(expenseRepositoryProvider).watchAll(),
);
