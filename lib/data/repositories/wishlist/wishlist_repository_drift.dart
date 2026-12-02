import 'package:drift/drift.dart';

import '../../../domain/models/wish_item.dart';
import '../../../utils/ids.dart';
import '../../../utils/result.dart';
import '../../services/database/app_database.dart';
import '../../services/database/mappers.dart';
import '../../services/database/table_watcher.dart';
import 'wishlist_repository.dart';

/// [WishlistRepository] stored in the on-device database and synced to
/// Supabase. Deleting marks the row deleted so the removal syncs too.
class WishlistRepositoryDrift extends WishlistRepository with TableWatcher {
  WishlistRepositoryDrift(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    watchTables(_db, [_db.wishItems]);
  }

  final AppDatabase _db;
  final DateTime Function() _clock;

  @override
  Future<Result<List<WishItem>>> getItems() => guard(() async {
    final rows =
        await (_db.select(_db.wishItems)
              ..where((i) => i.deleted.equals(false))
              ..orderBy([(i) => OrderingTerm.asc(i.addedAt)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  });

  @override
  Future<Result<WishItem>> saveItem(WishItem item) => guard(() async {
    if (item.name.trim().isEmpty) throw Exception('Missing name');
    if (item.price <= 0) throw Exception('Invalid price');
    final saved = item.id.isEmpty
        ? WishItem(
            id: newId(),
            name: item.name.trim(),
            price: item.price,
            icon: item.icon,
            note: item.note,
            addedAt: item.addedAt,
            boughtAt: item.boughtAt,
            transactionId: item.transactionId,
          )
        : item;
    await _db
        .into(_db.wishItems)
        .insertOnConflictUpdate(saved.toCompanion(modifiedAt: _clock()));
    return saved;
  });

  @override
  Future<Result<void>> deleteItem(String id) => guard(() async {
    await (_db.update(_db.wishItems)..where((i) => i.id.equals(id))).write(
      WishItemsCompanion(
        deleted: const Value(true),
        dirty: const Value(true),
        modifiedAt: Value(_clock()),
      ),
    );
  });
}
