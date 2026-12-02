import 'package:drift/native.dart';
import 'package:flutter_expensetracker/data/repositories/wishlist/wishlist_repository_drift.dart';
import 'package:flutter_expensetracker/data/services/database/app_database.dart';
import 'package:flutter_expensetracker/domain/models/wish_item.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late WishlistRepositoryDrift repo;
  final now = DateTime(2026, 12, 2, 10);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = WishlistRepositoryDrift(db, clock: () => now);
  });

  tearDown(() async {
    repo.dispose();
    await db.close();
  });

  Future<List<WishItem>> items() async =>
      (await repo.getItems() as Ok<List<WishItem>>).value;

  test('saves, ticks off and removes items, marking them for sync', () async {
    final phone = (await repo.saveItem(
      WishItem(
        id: '',
        name: ' New phone ',
        price: 4500,
        icon: 'electronics',
        note: 'Game store',
        addedAt: now,
      ),
    ) as Ok<WishItem>).value;
    await repo.saveItem(
      WishItem(
        id: '',
        name: 'Bicycle',
        price: 1500,
        addedAt: now.add(const Duration(minutes: 1)),
      ),
    );
    await repo.saveItem(phone.copyWith(boughtAt: now, transactionId: 't-1'));

    final listed = await items();
    expect(listed.map((i) => (i.name, i.isBought)), [
      ('New phone', true),
      ('Bicycle', false),
    ]);
    expect(listed.first.transactionId, 't-1');
    expect(listed.first.icon, 'electronics');
    expect(listed.last.icon, 'wish');

    await repo.deleteItem(phone.id);
    expect((await items()).single.name, 'Bicycle');
    final row = await (db.select(
      db.wishItems,
    )..where((i) => i.id.equals(phone.id))).getSingle();
    expect(row.deleted, isTrue);
    expect(row.dirty, isTrue);
  });

  test('refuses an item without a name or price', () async {
    expect(
      await repo.saveItem(WishItem(id: '', name: ' ', price: 10, addedAt: now)),
      isA<Error<WishItem>>(),
    );
    expect(
      await repo.saveItem(
        WishItem(id: '', name: 'Shoes', price: 0, addedAt: now),
      ),
      isA<Error<WishItem>>(),
    );
  });
}
