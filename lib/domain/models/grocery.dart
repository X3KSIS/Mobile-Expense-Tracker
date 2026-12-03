/// An item on the shopping list.
class GroceryItem {
  const GroceryItem({
    required this.id,
    required this.name,
    required this.addedAt,
    this.quantity = 1,
    this.unit,
    this.checked = false,
    this.price,
    this.listId,
  });

  final String id;
  final String name;

  /// The [ShoppingList] it's on; null for the main shopping list.
  final String? listId;

  /// How many, or how much of [unit] (e.g. 2 for "2 L").
  final double quantity;

  /// e.g. "kg", "L", "pack"; null for a count ("× 2").
  final String? unit;

  /// In the basket already.
  final bool checked;

  /// What was paid for the whole line, once known.
  final double? price;

  /// When it went on the list, for keeping the list in order.
  final DateTime addedAt;

  /// The same name however it was typed ("Cooking  Oil" = "cooking oil").
  static String keyOf(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  String get key => keyOf(name);

  /// "2 L", "500 g", "× 3", or "" for a single item without a unit.
  String get quantityLabel => formatQuantity(quantity, unit);

  static String formatQuantity(double quantity, String? unit) {
    final number = quantity == quantity.roundToDouble()
        ? quantity.round().toString()
        : quantity.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
    final u = unit?.trim() ?? '';
    if (u.isNotEmpty) return '$number $u';
    return quantity == 1 ? '' : '× $number';
  }

  GroceryItem copyWith({
    String? id,
    String? name,
    double? quantity,
    String? unit,
    bool clearUnit = false,
    bool? checked,
    double? price,
    bool clearPrice = false,
    DateTime? addedAt,
    String? listId,
  }) => GroceryItem(
    id: id ?? this.id,
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    unit: clearUnit ? null : unit ?? this.unit,
    checked: checked ?? this.checked,
    price: clearPrice ? null : price ?? this.price,
    addedAt: addedAt ?? this.addedAt,
    listId: listId ?? this.listId,
  );

  @override
  bool operator ==(Object other) =>
      other is GroceryItem &&
      other.id == id &&
      other.name == name &&
      other.quantity == quantity &&
      other.unit == unit &&
      other.checked == checked &&
      other.price == price &&
      other.addedAt == addedAt &&
      other.listId == listId;

  @override
  int get hashCode =>
      Object.hash(id, name, quantity, unit, checked, price, addedAt, listId);
}

/// A shopping list the user added next to the main one, e.g. "Monthly
/// shop" or "Weekly top-up". Items on the main list have no list id.
class ShoppingList {
  const ShoppingList({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  /// The main list's name. It is always there and can't be renamed.
  static const String mainName = 'Shopping list';

  final String id;
  final String name;

  /// When it was made, for keeping the lists in order.
  final DateTime createdAt;

  ShoppingList copyWith({String? id, String? name}) => ShoppingList(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAt: createdAt,
  );

  @override
  bool operator ==(Object other) =>
      other is ShoppingList &&
      other.id == id &&
      other.name == name &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, name, createdAt);
}

/// What an item cost at a shop on a day.
class PriceRecord {
  const PriceRecord({
    required this.id,
    required this.itemName,
    required this.shop,
    required this.price,
    required this.date,
    this.quantity = 1,
    this.unit,
    this.transactionId,
  });

  final String id;
  final String itemName;
  final String shop;

  /// Paid for [quantity] of [unit].
  final double price;
  final double quantity;
  final String? unit;
  final DateTime date;

  /// The shopping trip's expense, when it came from Finish shopping.
  final String? transactionId;

  String get key => GroceryItem.keyOf(itemName);

  /// Price for one of [unit] (or one item), so different pack sizes
  /// compare.
  double get unitPrice => quantity > 0 ? price / quantity : price;

  /// "per L", "per kg", or "each".
  String get unitLabel {
    final u = unit?.trim() ?? '';
    return u.isEmpty ? 'each' : 'per $u';
  }

  @override
  bool operator ==(Object other) =>
      other is PriceRecord &&
      other.id == id &&
      other.itemName == itemName &&
      other.shop == shop &&
      other.price == price &&
      other.quantity == quantity &&
      other.unit == unit &&
      other.date == date &&
      other.transactionId == transactionId;

  @override
  int get hashCode => Object.hash(
    id,
    itemName,
    shop,
    price,
    quantity,
    unit,
    date,
    transactionId,
  );
}
