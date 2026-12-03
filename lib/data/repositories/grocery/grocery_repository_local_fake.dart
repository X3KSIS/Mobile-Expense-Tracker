import '../../../domain/models/grocery.dart';
import '../../../utils/result.dart';
import 'grocery_repository.dart';

/// In-memory [GroceryRepository] for tests and previews.
class GroceryRepositoryLocalFake extends GroceryRepository {
  GroceryRepositoryLocalFake({
    List<GroceryItem> items = const [],
    List<PriceRecord> records = const [],
    List<ShoppingList> lists = const [],
  }) : _items = [...items],
       _records = [...records],
       _lists = [...lists];

  final List<GroceryItem> _items;
  final List<ShoppingList> _lists;
  final List<PriceRecord> _records;
  int _nextId = 1;

  @override
  Future<Result<List<GroceryItem>>> getItems() async =>
      Result.ok([..._items]..sort((a, b) => a.addedAt.compareTo(b.addedAt)));

  @override
  Future<Result<List<ShoppingList>>> getLists() async => Result.ok(
    [..._lists]..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
  );

  @override
  Future<Result<ShoppingList>> saveList(ShoppingList list) async {
    final saved = list.id.isEmpty
        ? list.copyWith(id: 'list-${_nextId++}')
        : list;
    final index = _lists.indexWhere((l) => l.id == saved.id);
    if (index == -1) {
      _lists.add(saved);
    } else {
      _lists[index] = saved;
    }
    notifyListeners();
    return Result.ok(saved);
  }

  @override
  Future<Result<void>> deleteList(String id) async {
    _lists.removeWhere((l) => l.id == id);
    _items.removeWhere((i) => i.listId == id);
    notifyListeners();
    return const Result.ok(null);
  }

  @override
  Future<Result<GroceryItem>> saveItem(GroceryItem item) async {
    final saved = item.id.isEmpty
        ? item.copyWith(id: 'item-${_nextId++}')
        : item;
    final index = _items.indexWhere((i) => i.id == saved.id);
    if (index == -1) {
      _items.add(saved);
    } else {
      _items[index] = saved;
    }
    notifyListeners();
    return Result.ok(saved);
  }

  @override
  Future<Result<void>> removeItems(Iterable<String> ids) async {
    final remove = ids.toSet();
    _items.removeWhere((i) => remove.contains(i.id));
    notifyListeners();
    return const Result.ok(null);
  }

  @override
  Future<Result<List<PriceRecord>>> getPriceRecords() async =>
      Result.ok([..._records]..sort((a, b) => b.date.compareTo(a.date)));

  @override
  Future<Result<void>> addPriceRecords(List<PriceRecord> records) async {
    for (final r in records) {
      _records.add(
        r.id.isNotEmpty
            ? r
            : PriceRecord(
                id: 'price-${_nextId++}',
                itemName: r.itemName,
                shop: r.shop,
                price: r.price,
                quantity: r.quantity,
                unit: r.unit,
                date: r.date,
                transactionId: r.transactionId,
              ),
      );
    }
    notifyListeners();
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deletePriceRecord(String id) async {
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
    return const Result.ok(null);
  }
}
