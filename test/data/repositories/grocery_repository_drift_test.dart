import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_expensetracker/data/repositories/grocery/grocery_repository_drift.dart';
import 'package:flutter_expensetracker/data/services/database/app_database.dart';
import 'package:flutter_expensetracker/domain/models/grocery.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late GroceryRepositoryDrift repo;
  final now = DateTime(2026, 11, 29, 10);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = GroceryRepositoryDrift(db, clock: () => now);
  });

  tearDown(() async {
    repo.dispose();
    await db.close();
  });

  Future<List<GroceryItem>> items() async =>
      (await repo.getItems() as Ok<List<GroceryItem>>).value;

  test('saves, edits and removes list items, marking them for sync', () async {
    final bread = (await repo.saveItem(
      GroceryItem(id: '', name: 'Bread', addedAt: now),
    ) as Ok<GroceryItem>).value;
    await repo.saveItem(
      GroceryItem(
        id: '',
        name: 'Oil',
        quantity: 2,
        unit: 'L',
        addedAt: now.add(const Duration(minutes: 1)),
      ),
    );
    await repo.saveItem(bread.copyWith(checked: true, price: 28));

    expect((await items()).map((i) => (i.name, i.checked, i.price)), [
      ('Bread', true, 28.0),
      ('Oil', false, null),
    ]);

    await repo.removeItems([bread.id]);
    expect((await items()).single.name, 'Oil');
    final row = await (db.select(
      db.groceryItems,
    )..where((i) => i.id.equals(bread.id))).getSingle();
    expect(row.deleted, isTrue);
    expect(row.dirty, isTrue);
  });

  test('stores price records newest first and deletes them', () async {
    await repo.addPriceRecords([
      PriceRecord(
        id: '',
        itemName: 'Cooking Oil',
        shop: 'Shoprite',
        price: 89,
        quantity: 2,
        unit: 'L',
        date: DateTime(2026, 11, 1),
      ),
      PriceRecord(
        id: '',
        itemName: 'Bread',
        shop: 'Pick n Pay',
        price: 25,
        date: DateTime(2026, 11, 20),
      ),
    ]);
    final records =
        (await repo.getPriceRecords() as Ok<List<PriceRecord>>).value;
    expect(records.map((r) => r.itemName), ['Bread', 'Cooking Oil']);
    final row = await (db.select(
      db.priceRecords,
    )..where((r) => r.itemName.equals('Cooking Oil'))).getSingle();
    expect(row.itemKey, 'cooking oil');

    await repo.deletePriceRecord(records.first.id);
    final left = (await repo.getPriceRecords() as Ok<List<PriceRecord>>).value;
    expect(left.single.itemName, 'Cooking Oil');
  });

  test('notifies when the tables change', () async {
    var notified = 0;
    repo.addListener(() => notified++);
    await db
        .into(db.priceRecords)
        .insert(
          PriceRecordsCompanion.insert(
            id: 'x',
            itemName: 'Sugar',
            itemKey: 'sugar',
            shop: '',
            price: 30,
            recordedAt: now,
            modifiedAt: now,
            dirty: const Value(false),
          ),
        );
    await pumpEventQueue();
    expect(notified, greaterThan(0));
  });

  test('lists are added, renamed and deleted with their items', () async {
    final monthly = (await repo.saveList(
      ShoppingList(id: '', name: 'Monthly shop', createdAt: now),
    ) as Ok<ShoppingList>).value;
    expect(monthly.id, isNotEmpty);
    await repo.saveItem(
      GroceryItem(id: '', name: 'Rice', addedAt: now, listId: monthly.id),
    );
    await repo.saveItem(GroceryItem(id: '', name: 'Bread', addedAt: now));
    expect(
      (await items()).firstWhere((i) => i.name == 'Rice').listId,
      monthly.id,
    );

    await repo.saveList(monthly.copyWith(name: 'Month end'));
    final lists = (await repo.getLists() as Ok<List<ShoppingList>>).value;
    expect(lists.single.name, 'Month end');

    await repo.deleteList(monthly.id);
    expect((await repo.getLists() as Ok<List<ShoppingList>>).value, isEmpty);
    // Only the main list's item is left; the deletions wait to sync.
    expect((await items()).map((i) => i.name), ['Bread']);
    final row = await (db.select(db.shoppingLists)).getSingle();
    expect(row.deleted, isTrue);
    expect(row.dirty, isTrue);
  });
}
