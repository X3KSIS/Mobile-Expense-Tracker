import 'package:flutter/foundation.dart';

import '../../../data/repositories/grocery/grocery_repository.dart';
import '../../../domain/models/grocery.dart';
import '../../../domain/models/price_trends.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// State for the price tracker: every item bought with its latest price
/// and how it moved, how the basket compares with a few months ago, and
/// one item's history. Reloads when prices change.
class PriceTrackerViewModel extends ChangeNotifier {
  PriceTrackerViewModel({
    required this._groceryRepository,
    this.itemKey,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _groceryRepository.addListener(_reload);
    load = Command0<void>(_load)..execute();
    deleteRecord = Command1<void, String>(_groceryRepository.deletePriceRecord);
  }

  final GroceryRepository _groceryRepository;
  final DateTime Function() _clock;

  /// The item a detail page shows (a [GroceryItem.keyOf] key), or null
  /// for the whole tracker.
  final String? itemKey;

  late final Command0<void> load;
  late final Command1<void, String> deleteRecord;

  List<ItemTrend> _trends = const [];
  bool _loaded = false;
  bool _disposed = false;

  DateTime get now => _clock();

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  bool get isEmpty => _loaded && _trends.isEmpty;

  /// Each item bought, most recently bought first.
  List<ItemTrend> get trends => _trends;

  /// How the basket compares with about three months ago, or null.
  double? get basketChange => PriceTrends.basketChange(_trends, _clock());

  /// The item [itemKey] names, or null.
  ItemTrend? get item {
    final key = itemKey;
    if (key == null) return null;
    return _trends.where((t) => t.latest.key == key).firstOrNull;
  }

  bool _reloadAgain = false;

  /// Reloads, or, when a load is already running (it may have read the
  /// data before this change), loads once more after it.
  void _reload() {
    if (_disposed) return;
    if (load.running) {
      _reloadAgain = true;
      return;
    }
    load.execute().then((_) {
      if (_reloadAgain && !_disposed) {
        _reloadAgain = false;
        _reload();
      }
    });
  }

  Future<Result<void>> _load() async {
    final result = await _groceryRepository.getPriceRecords();
    switch (result) {
      case Ok(:final value):
        _trends = PriceTrends.compute(value, _clock());
        _loaded = true;
        _notify();
        return const Result.ok(null);
      case Error(:final error):
        _notify();
        return Result.error(error);
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _groceryRepository.removeListener(_reload);
    load.dispose();
    deleteRecord.dispose();
    super.dispose();
  }
}
