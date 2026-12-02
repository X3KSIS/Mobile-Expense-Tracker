/// Something the user is saving up for, on the wishlist.
class WishItem {
  const WishItem({
    required this.id,
    required this.name,
    required this.price,
    required this.addedAt,
    this.icon = 'wish',
    this.note,
    this.boughtAt,
    this.transactionId,
  });

  final String id;
  final String name;

  /// What it costs, positive.
  final double price;

  /// Icon key, resolved by `CategoryIcons`.
  final String icon;

  /// e.g. where to buy it or which model.
  final String? note;

  /// When it went on the list, for keeping the list in order.
  final DateTime addedAt;

  /// When it was bought, or null while still wanted.
  final DateTime? boughtAt;

  /// The expense that recorded the purchase, when bought.
  final String? transactionId;

  bool get isBought => boughtAt != null;

  /// How much of [price] [saved] covers, from 0 to 1.
  double coveredBy(double saved) {
    if (price <= 0) return 1;
    if (saved <= 0) return 0;
    return saved >= price ? 1 : saved / price;
  }

  WishItem copyWith({
    String? name,
    double? price,
    String? icon,
    String? note,
    bool clearNote = false,
    DateTime? boughtAt,
    String? transactionId,
  }) => WishItem(
    id: id,
    name: name ?? this.name,
    price: price ?? this.price,
    icon: icon ?? this.icon,
    note: clearNote ? null : (note ?? this.note),
    addedAt: addedAt,
    boughtAt: boughtAt ?? this.boughtAt,
    transactionId: transactionId ?? this.transactionId,
  );

  @override
  bool operator ==(Object other) =>
      other is WishItem &&
      other.id == id &&
      other.name == name &&
      other.price == price &&
      other.icon == icon &&
      other.note == note &&
      other.addedAt == addedAt &&
      other.boughtAt == boughtAt &&
      other.transactionId == transactionId;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    price,
    icon,
    note,
    addedAt,
    boughtAt,
    transactionId,
  );

  @override
  String toString() => 'WishItem($name, $price)';
}
