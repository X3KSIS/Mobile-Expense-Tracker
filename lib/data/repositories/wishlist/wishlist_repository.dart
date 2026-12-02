import 'package:flutter/foundation.dart';

import '../../../domain/models/wish_item.dart';
import '../../../utils/result.dart';

/// Source of truth for the wishlist: things the user is saving up for.
/// Notifies after every change.
abstract class WishlistRepository extends ChangeNotifier {
  /// Every item, still wanted and bought, in the order they were added.
  Future<Result<List<WishItem>>> getItems();

  /// Adds [item] when its id is empty, otherwise replaces the item with
  /// the same id.
  Future<Result<WishItem>> saveItem(WishItem item);

  /// Takes the item off the list.
  Future<Result<void>> deleteItem(String id);
}
