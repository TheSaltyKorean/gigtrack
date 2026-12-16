import 'package:drift/drift.dart';

import '../core/receipt_parser.dart';
import 'database.dart';

class ExpenseRepository {
  ExpenseRepository(this._db);

  final AppDatabase _db;

  Stream<List<Expense>> watchAll() {
    final q = _db.select(_db.expenses)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.date)])
      ..limit(200);
    return q.watch();
  }

  Future<Expense?> get(String id) => (_db.select(
    _db.expenses,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Expense> add({
    required DateTime date,
    required String category,
    required int amountCents,
    String? vendor,
    String? notes,
    String? receiptPath,
    double? gallons,
    double businessUsePercent = 100,
    String? vehicleId,
  }) async {
    final e = await _db
        .into(_db.expenses)
        .insertReturning(
          ExpensesCompanion.insert(
            date: date,
            category: category,
            amountCents: amountCents,
            vendor: Value(vendor),
            notes: Value(notes),
            receiptPath: Value(receiptPath),
            gallons: Value(gallons),
            businessUsePercent: Value(businessUsePercent),
            vehicleId: Value(vehicleId),
          ),
        );
    await learn(vendor, category);
    return e;
  }

  Future<void> update(
    String id, {
    required DateTime date,
    required String category,
    required int amountCents,
    String? vendor,
    String? notes,
    double? gallons,
    double businessUsePercent = 100,
  }) async {
    await (_db.update(_db.expenses)..where((t) => t.id.equals(id))).write(
      ExpensesCompanion(
        date: Value(date),
        category: Value(category),
        amountCents: Value(amountCents),
        vendor: Value(vendor),
        notes: Value(notes),
        gallons: Value(gallons),
        businessUsePercent: Value(businessUsePercent),
        updatedAt: Value(DateTime.now()),
      ),
    );
    await learn(vendor, category);
  }

  /// Soft delete (tombstone) so the deletion can sync.
  Future<void> delete(String id) {
    final now = DateTime.now();
    return (_db.update(_db.expenses)..where((t) => t.id.equals(id))).write(
      ExpensesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  /// Remembers that [vendor] belongs in [category], so the next receipt from
  /// them is filed correctly without asking.
  Future<void> learn(String? vendor, String category) async {
    if (vendor == null) return;
    final key = vendorKey(vendor);
    if (key.isEmpty) return;
    await _db.transaction(() async {
      final existing = await (_db.select(
        _db.merchants,
      )..where((t) => t.nameKey.equals(key))).getSingleOrNull();
      if (existing == null) {
        await _db
            .into(_db.merchants)
            .insert(
              MerchantsCompanion.insert(nameKey: key, category: category),
            );
      } else if (existing.category != category || existing.deletedAt != null) {
        await (_db.update(
          _db.merchants,
        )..where((t) => t.id.equals(existing.id))).write(
          MerchantsCompanion(
            category: Value(category),
            deletedAt: const Value(null),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
    });
  }

  /// vendorKey -> category for every remembered vendor.
  Future<Map<String, String>> learnedCategories() async {
    final rows = await (_db.select(
      _db.merchants,
    )..where((t) => t.deletedAt.isNull())).get();
    return {for (final r in rows) r.nameKey: r.category};
  }

  Future<ReceiptParser> parser() async =>
      ReceiptParser(learned: await learnedCategories());
}
