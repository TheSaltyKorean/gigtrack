import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/receipt_parser.dart';
import 'package:gigtrack/data/database.dart';
import 'package:gigtrack/data/expense_repository.dart';

void main() {
  late AppDatabase db;
  late ExpenseRepository repo;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = ExpenseRepository(db);
  });
  tearDown(() => db.close());

  Future<Expense> addGas({String vendor = 'Shell', String category = 'gas'}) =>
      repo.add(
        date: DateTime(2026, 12, 15),
        category: category,
        amountCents: 3682,
        vendor: vendor,
        gallons: 10.5,
      );

  test('add stores cents, defaults to 100% business use', () async {
    final e = await addGas();
    expect(e.amountCents, 3682);
    expect(e.businessUsePercent, 100);
    expect((await repo.watchAll().first).single.id, e.id);
  });

  test('update changes fields and bumps updatedAt', () async {
    final e = await addGas();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.update(
      e.id,
      date: e.date,
      category: 'gas',
      amountCents: 4000,
      vendor: 'Shell',
      businessUsePercent: 80,
    );
    final u = (await repo.get(e.id))!;
    expect(u.amountCents, 4000);
    expect(u.businessUsePercent, 80);
    expect(u.updatedAt.isAfter(e.updatedAt), isTrue);
  });

  test('delete tombstones and hides the expense', () async {
    final e = await addGas();
    await repo.delete(e.id);
    expect(await repo.watchAll().first, isEmpty);
    expect((await repo.get(e.id))!.deletedAt, isNotNull);
  });

  test('saving remembers the vendor category for next time', () async {
    await addGas(vendor: 'Joes Garage', category: 'maintenance');
    final learned = await repo.learnedCategories();
    expect(learned[vendorKey('Joes Garage')], 'maintenance');

    final r = (await repo.parser()).parse('Joes Garage\nTotal \$20.00');
    expect(r.category, 'maintenance');
  });

  test('correcting a category updates the learned rule', () async {
    final e = await addGas(vendor: 'Costco', category: 'gas');
    await repo.update(
      e.id,
      date: e.date,
      category: 'supplies',
      amountCents: e.amountCents,
      vendor: 'Costco',
    );
    expect((await repo.learnedCategories())[vendorKey('Costco')], 'supplies');
    expect(await db.select(db.merchants).get(), hasLength(1));
  });

  test('no vendor means nothing is learned', () async {
    await repo.add(
      date: DateTime(2026, 12, 15),
      category: 'other',
      amountCents: 100,
    );
    expect(await repo.learnedCategories(), isEmpty);
  });
}
