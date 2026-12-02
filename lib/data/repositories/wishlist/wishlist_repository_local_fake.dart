import '../../../domain/models/wish_item.dart';
import '../../../utils/result.dart';
import 'wishlist_repository.dart';

/// In-memory [WishlistRepository] for tests.
class WishlistRepositoryLocalFake extends WishlistRepository {
  WishlistRepositoryLocalFake({List<WishItem> items = const []})
    : _items = [...items];

  final List<WishItem> _items;
  int _nextId = 1;

  @override
  Future<Result<List<WishItem>>> getItems() async {
    final sorted = [..._items]..sort((a, b) => a.addedAt.compareTo(b.addedAt));
    return Result.ok(List.unmodifiable(sorted));
  }

  @override
  Future<Result<WishItem>> saveItem(WishItem item) async {
    if (item.name.trim().isEmpty || item.price <= 0) {
      return Result.error(Exception('Invalid item'));
    }
    final saved = item.id.isEmpty
        ? WishItem(
            id: 'wish-${_nextId++}',
            name: item.name.trim(),
            price: item.price,
            icon: item.icon,
            note: item.note,
            addedAt: item.addedAt,
            boughtAt: item.boughtAt,
            transactionId: item.transactionId,
          )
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
  Future<Result<void>> deleteItem(String id) async {
    _items.removeWhere((i) => i.id == id);
    notifyListeners();
    return const Result.ok(null);
  }
}
