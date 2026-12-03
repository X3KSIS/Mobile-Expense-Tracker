import 'package:drift/drift.dart';

import '../../../domain/models/grocery.dart';
import '../../../utils/ids.dart';
import '../../../utils/result.dart';
import '../../services/database/app_database.dart';
import '../../services/database/mappers.dart';
import '../../services/database/table_watcher.dart';
import 'grocery_repository.dart';

/// [GroceryRepository] stored in the on-device database and synced to
/// Supabase. Removing marks rows deleted so the removal syncs too.
class GroceryRepositoryDrift extends GroceryRepository with TableWatcher {
  GroceryRepositoryDrift(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    watchTables(_db, [_db.shoppingLists, _db.groceryItems, _db.priceRecords]);
  }

  final AppDatabase _db;
  final DateTime Function() _clock;

  @override
  Future<Result<List<GroceryItem>>> getItems() => guard(() async {
    final rows =
        await (_db.select(_db.groceryItems)
              ..where((i) => i.deleted.equals(false))
              ..orderBy([(i) => OrderingTerm.asc(i.addedAt)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  });

  @override
  Future<Result<List<ShoppingList>>> getLists() => guard(() async {
    final rows =
        await (_db.select(_db.shoppingLists)
              ..where((l) => l.deleted.equals(false))
              ..orderBy([(l) => OrderingTerm.asc(l.createdAt)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  });

  @override
  Future<Result<ShoppingList>> saveList(ShoppingList list) => guard(() async {
    final saved = list.id.isEmpty ? list.copyWith(id: newId()) : list;
    await _db
        .into(_db.shoppingLists)
        .insertOnConflictUpdate(saved.toCompanion(modifiedAt: _clock()));
    return saved;
  });

  @override
  Future<Result<void>> deleteList(String id) => guard(() async {
    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(
        _db.groceryItems,
      )..where((i) => i.listId.equals(id))).write(
        GroceryItemsCompanion(
          deleted: const Value(true),
          dirty: const Value(true),
          modifiedAt: Value(now),
        ),
      );
      await (_db.update(
        _db.shoppingLists,
      )..where((l) => l.id.equals(id))).write(
        ShoppingListsCompanion(
          deleted: const Value(true),
          dirty: const Value(true),
          modifiedAt: Value(now),
        ),
      );
    });
  });

  @override
  Future<Result<GroceryItem>> saveItem(GroceryItem item) => guard(() async {
    final saved = item.id.isEmpty ? item.copyWith(id: newId()) : item;
    await _db
        .into(_db.groceryItems)
        .insertOnConflictUpdate(saved.toCompanion(modifiedAt: _clock()));
    return saved;
  });

  @override
  Future<Result<void>> removeItems(Iterable<String> ids) => guard(() async {
    final list = ids.toList();
    if (list.isEmpty) return;
    await (_db.update(_db.groceryItems)..where((i) => i.id.isIn(list))).write(
      GroceryItemsCompanion(
        deleted: const Value(true),
        dirty: const Value(true),
        modifiedAt: Value(_clock()),
      ),
    );
  });

  @override
  Future<Result<List<PriceRecord>>> getPriceRecords() => guard(() async {
    final rows =
        await (_db.select(_db.priceRecords)
              ..where((r) => r.deleted.equals(false))
              ..orderBy([(r) => OrderingTerm.desc(r.recordedAt)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  });

  @override
  Future<Result<void>> addPriceRecords(List<PriceRecord> records) =>
      guard(() async {
        if (records.isEmpty) return;
        final now = _clock();
        await _db.batch((batch) {
          for (final r in records) {
            final record = r.id.isEmpty ? _withId(r) : r;
            batch.insert(
              _db.priceRecords,
              record.toCompanion(modifiedAt: now),
              mode: InsertMode.insertOrReplace,
            );
          }
        });
      });

  static PriceRecord _withId(PriceRecord r) => PriceRecord(
    id: newId(),
    itemName: r.itemName,
    shop: r.shop,
    price: r.price,
    quantity: r.quantity,
    unit: r.unit,
    date: r.date,
    transactionId: r.transactionId,
  );

  @override
  Future<Result<void>> deletePriceRecord(String id) => guard(() async {
    await (_db.update(_db.priceRecords)..where((r) => r.id.equals(id))).write(
      PriceRecordsCompanion(
        deleted: const Value(true),
        dirty: const Value(true),
        modifiedAt: Value(_clock()),
      ),
    );
  });
}
