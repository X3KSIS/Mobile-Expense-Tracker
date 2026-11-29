import 'grocery.dart';

/// One item's prices over time: the latest, how it moved, and where it
/// has been cheapest.
class ItemTrend {
  const ItemTrend({
    required this.name,
    required this.history,
    required this.latest,
    this.previous,
    this.cheapestShop,
  });

  final String name;

  /// Every record for the item, newest first.
  final List<PriceRecord> history;
  final PriceRecord latest;

  /// The last record on an earlier day than [latest], to compare with.
  final PriceRecord? previous;

  /// The shop with the lowest unit price over the last
  /// [PriceTrends.cheapestDays] days, when more than one shop sold it.
  final String? cheapestShop;

  /// How [latest]'s unit price compares with [previous], as a fraction
  /// (0.12 is 12% more); null without an earlier price or a matching unit.
  double? get change {
    final before = previous;
    if (before == null || before.unitPrice <= 0) return null;
    if (_unit(before) != _unit(latest)) return null;
    return latest.unitPrice / before.unitPrice - 1;
  }

  static String _unit(PriceRecord r) => r.unit?.trim().toLowerCase() ?? '';
}

/// Price trends worked out from the price records.
abstract final class PriceTrends {
  /// How far back [ItemTrend.cheapestShop] looks.
  static const int cheapestDays = 90;

  /// How far back [basketChange] compares.
  static const int basketDays = 90;

  /// Fewest items [basketChange] needs to say anything.
  static const int basketMinItems = 3;

  /// Each item bought, most recently bought first.
  static List<ItemTrend> compute(List<PriceRecord> records, DateTime now) {
    final groups = <String, List<PriceRecord>>{};
    for (final r in records) {
      groups.putIfAbsent(r.key, () => []).add(r);
    }
    final trends = [for (final group in groups.values) _trend(group, now)]
      ..sort((a, b) => b.latest.date.compareTo(a.latest.date));
    return trends;
  }

  static ItemTrend _trend(List<PriceRecord> group, DateTime now) {
    final history = [...group]..sort((a, b) => b.date.compareTo(a.date));
    final latest = history.first;
    final previous = history
        .skip(1)
        .where((r) => !_sameDay(r.date, latest.date))
        .firstOrNull;
    final since = now.subtract(const Duration(days: cheapestDays));
    final best = <String, double>{};
    for (final r in history) {
      if (r.date.isBefore(since)) continue;
      final shop = r.shop.trim();
      if (shop.isEmpty) continue;
      final current = best[shop];
      if (current == null || r.unitPrice < current) best[shop] = r.unitPrice;
    }
    final cheapest = best.length < 2
        ? null
        : best.entries.reduce((a, b) => b.value < a.value ? b : a).key;
    return ItemTrend(
      name: latest.itemName,
      history: history,
      latest: latest,
      previous: previous,
      cheapestShop: cheapest,
    );
  }

  /// How the items bought lately cost compared with about [basketDays]
  /// days ago, as a fraction (0.08 is 8% more), or null with fewer than
  /// [basketMinItems] items priced both then and lately.
  ///
  /// For each item: its latest unit price (bought in the last 30 days)
  /// against its unit price nearest [basketDays] days ago (at least 30
  /// days before the latest). The totals of both are compared, so pricier
  /// items count for more.
  static double? basketChange(List<ItemTrend> trends, DateTime now) {
    final recent = now.subtract(const Duration(days: 30));
    final target = now.subtract(const Duration(days: basketDays));
    var then = 0.0;
    var lately = 0.0;
    var items = 0;
    for (final t in trends) {
      if (t.latest.date.isBefore(recent)) continue;
      final cutoff = t.latest.date.subtract(const Duration(days: 30));
      final unit = ItemTrend._unit(t.latest);
      final older = t.history.where(
        (r) => r.date.isBefore(cutoff) && ItemTrend._unit(r) == unit,
      );
      if (older.isEmpty) continue;
      final base = older.reduce(
        (a, b) =>
            (a.date.difference(target).abs() <= b.date.difference(target).abs())
            ? a
            : b,
      );
      if (base.unitPrice <= 0) continue;
      then += base.unitPrice;
      lately += t.latest.unitPrice;
      items++;
    }
    if (items < basketMinItems || then <= 0) return null;
    return lately / then - 1;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
