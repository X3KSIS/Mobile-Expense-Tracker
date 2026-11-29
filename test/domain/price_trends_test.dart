import 'package:flutter_expensetracker/domain/models/grocery.dart';
import 'package:flutter_expensetracker/domain/models/price_trends.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 29, 10);
  var n = 0;

  PriceRecord r(
    String name,
    double price,
    DateTime date, {
    String shop = 'Shoprite',
    double quantity = 1,
    String? unit,
  }) => PriceRecord(
    id: 'r${n++}',
    itemName: name,
    shop: shop,
    price: price,
    quantity: quantity,
    unit: unit,
    date: date,
  );

  test('quantities read naturally', () {
    expect(GroceryItem.formatQuantity(1, null), '');
    expect(GroceryItem.formatQuantity(3, null), '× 3');
    expect(GroceryItem.formatQuantity(2, 'L'), '2 L');
    expect(GroceryItem.formatQuantity(0.5, 'kg'), '0.5 kg');
    expect(GroceryItem.keyOf('  Cooking   Oil '), 'cooking oil');
  });

  test('groups an item however it was typed, newest first', () {
    final trends = PriceTrends.compute([
      r('Bread', 25, DateTime(2026, 11, 1)),
      r('Cooking oil', 89, DateTime(2026, 11, 20), quantity: 2, unit: 'L'),
      r('bread', 28, DateTime(2026, 11, 22)),
    ], now);

    expect(trends.map((t) => t.name), ['bread', 'Cooking oil']);
    final bread = trends.first;
    expect(bread.history, hasLength(2));
    expect(bread.change, closeTo(0.12, 0.0001));
    expect(trends.last.latest.unitPrice, 44.5);
    expect(trends.last.change, isNull, reason: 'only one price');
  });

  test('compares with an earlier day, by unit price', () {
    final trend = PriceTrends.compute([
      r('Oil', 80, DateTime(2026, 10, 1), quantity: 2, unit: 'L'),
      r('Oil', 45, DateTime(2026, 11, 20), unit: 'L'),
      r('Oil', 46, DateTime(2026, 11, 20, 18), unit: 'L'),
    ], now).single;

    expect(trend.latest.price, 46);
    expect(trend.previous!.date, DateTime(2026, 10, 1));
    expect(trend.change, closeTo(46 / 40 - 1, 0.0001));
  });

  test('no change when the units differ', () {
    final trend = PriceTrends.compute([
      r('Sugar', 30, DateTime(2026, 10, 1)),
      r('Sugar', 60, DateTime(2026, 11, 1), quantity: 2, unit: 'kg'),
    ], now).single;
    expect(trend.change, isNull);
  });

  test('names the cheapest shop when several sold it lately', () {
    final trend = PriceTrends.compute([
      r('Milk', 32, DateTime(2026, 11, 2), shop: 'Shoprite'),
      r('Milk', 29, DateTime(2026, 11, 10), shop: 'Pick n Pay'),
      r('Milk', 31, DateTime(2026, 11, 25), shop: 'Shoprite'),
      // Too long ago to count.
      r('Milk', 20, DateTime(2026, 5, 1), shop: 'Choppies'),
    ], now).single;
    expect(trend.cheapestShop, 'Pick n Pay');

    final one = PriceTrends.compute([
      r('Eggs', 60, DateTime(2026, 11, 2)),
      r('Eggs', 62, DateTime(2026, 11, 20)),
    ], now).single;
    expect(one.cheapestShop, isNull);
  });

  test('the basket compares lately with about three months ago', () {
    final records = [
      for (final (name, then, lately) in [
        ('Bread', 25.0, 28.0),
        ('Milk', 30.0, 33.0),
        ('Oil', 85.0, 90.0),
      ]) ...[
        r(name, then, DateTime(2026, 8, 30)),
        r(name, lately, DateTime(2026, 11, 25)),
      ],
    ];
    final change = PriceTrends.basketChange(
      PriceTrends.compute(records, now),
      now,
    );
    expect(change, closeTo(151 / 140 - 1, 0.0001));

    // Two items aren't enough to say.
    expect(
      PriceTrends.basketChange(
        PriceTrends.compute(records.take(4).toList(), now),
        now,
      ),
      isNull,
    );
  });
}
