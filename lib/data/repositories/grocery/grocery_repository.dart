import 'package:flutter/foundation.dart';

import '../../../domain/models/grocery.dart';
import '../../../utils/result.dart';

/// Source of truth for the shopping list and the prices paid for items.
/// Notifies after every change.
abstract class GroceryRepository extends ChangeNotifier {
  /// The shopping list, in the order items were added.
  Future<Result<List<GroceryItem>>> getItems();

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
