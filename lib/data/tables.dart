import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Public so drift's generated code (a part of database.dart) can reference it.
const gigUuid = Uuid();

/// Columns shared by every synced table: UUID id, timestamps, tombstone.
mixin SyncColumns on Table {
  TextColumn get id => text().clientDefault(() => gigUuid.v4())();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Vehicles extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get make => text().nullable()();
  TextColumn get model => text().nullable()();
  IntColumn get year => integer().nullable()();
  RealColumn get startOdometer => real().nullable()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
}

class Trips extends Table with SyncColumns {
  TextColumn get vehicleId => text().nullable().references(Vehicles, #id)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  RealColumn get distanceMeters => real().withDefault(const Constant(0))();
  TextColumn get startAddress => text().nullable()();
  TextColumn get endAddress => text().nullable()();

  /// 'business' | 'personal' | 'unclassified'
  TextColumn get purpose =>
      text().withDefault(const Constant('unclassified'))();

  /// 'uber' | 'lyft' | 'favor' | custom platform key
  TextColumn get platform => text().nullable()();

  /// 'waiting' | 'to_pickup' | 'with_passenger'
  TextColumn get phase => text().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isManual => boolean().withDefault(const Constant(false))();
}

class TripPoints extends Table with SyncColumns {
  TextColumn get tripId => text().references(Trips, #id)();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get accuracy => real().nullable()();
  DateTimeColumn get recordedAt => dateTime()();
}

class Expenses extends Table with SyncColumns {
  TextColumn get vehicleId => text().nullable().references(Vehicles, #id)();
  DateTimeColumn get date => dateTime()();
  TextColumn get vendor => text().nullable()();
  TextColumn get category => text()();

  /// Stored in cents to avoid floating-point errors.
  IntColumn get amountCents => integer()();
  TextColumn get notes => text().nullable()();
  TextColumn get receiptPath => text().nullable()();
  RealColumn get gallons => real().nullable()();
  RealColumn get businessUsePercent =>
      real().withDefault(const Constant(100))();
}

/// Learned vendor -> category rules (from user corrections).
class Merchants extends Table with SyncColumns {
  TextColumn get nameKey => text().unique()();
  TextColumn get category => text()();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column> get primaryKey => {key};
}
