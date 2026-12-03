import 'package:flutter/foundation.dart';

import '../../../domain/models/grocery.dart';
import '../../../utils/result.dart';

/// Source of truth for the shopping lists and the prices paid for items.
/// Notifies after every change.
abstract class GroceryRepository extends ChangeNotifier {
  /// Items on every list, in the order they were added.
  Future<Result<List<GroceryItem>>> getItems();

  /// The lists added next to the main one, oldest first.
  Future<Result<List<ShoppingList>>> getLists();

  /// Adds [list] when its id is empty, otherwise renames it.
  Future<Result<ShoppingList>> saveList(ShoppingList list);

  /// Deletes the list with [id] and every item on it.
  Future<Result<void>> deleteList(String id);

  /// Adds [item] when its id is empty, otherwise replaces the item with
  /// the same id.
  Future<Result<GroceryItem>> saveItem(GroceryItem item);

  /// Takes the items with [ids] off the list.
  Future<Result<void>> removeItems(Iterable<String> ids);

  /// Every price recorded, newest first.
  Future<Result<List<PriceRecord>>> getPriceRecords();

  /// Stores [records] (empty ids get new ones).
  Future<Result<void>> addPriceRecords(List<PriceRecord> records);

  Future<Result<void>> deletePriceRecord(String id);
}
