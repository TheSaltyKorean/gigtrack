import 'package:drift/drift.dart';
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

/// Trips and expenses from [start] on, for the dashboard (the list screens
/// cap how many they load; totals must not).
final tripsSinceProvider = StreamProvider.family<List<Trip>, DateTime>((
  ref,
  start,
) {
  final db = ref.watch(databaseProvider);
  final q = db.select(db.trips)
    ..where(
      (t) => t.deletedAt.isNull() & t.startedAt.isBiggerOrEqualValue(start),
    );
  return q.watch();
});

final expensesSinceProvider = StreamProvider.family<List<Expense>, DateTime>((
  ref,
  start,
) {
  final db = ref.watch(databaseProvider);
  final q = db.select(db.expenses)
    ..where((t) => t.deletedAt.isNull() & t.date.isBiggerOrEqualValue(start));
  return q.watch();
});

final lookupAddressesProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchLookupAddresses(),
);

final aiFallbackProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchAiFallback(),
);

final syncEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSyncEnabled(),
);

final lastSyncedProvider = StreamProvider<DateTime?>(
  (ref) => ref.watch(settingsRepositoryProvider).watchLastSynced(),
);
