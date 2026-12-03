import 'package:flutter/foundation.dart';

import '../../../data/repositories/category/category_repository.dart';
import '../../../data/repositories/grocery/grocery_repository.dart';
import '../../../data/repositories/settings/settings_repository.dart';
import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../data/repositories/wallet/wallet_repository.dart';
import '../../../domain/models/grocery.dart';
import '../../../domain/models/transaction.dart';
import '../../../domain/models/transaction_category.dart';
import '../../../domain/models/transaction_draft.dart';
import '../../../domain/models/wallet.dart';
import '../../../utils/command.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';

/// What the add field submits.
typedef AddItemInput = ({String name, String quantity, String? unit});

/// What the Finish shopping sheet submits. An empty [total] uses the
/// prices entered in the basket.
typedef FinishInput = ({String shop, String? walletId, String total});

/// What Finish shopping recorded, for the confirmation.
typedef FinishedTrip = ({String shop, double total, int prices});

/// What the list sheet submits: [list] is null for a new list.
typedef ListInput = ({ShoppingList? list, String name});

/// Why a list change was refused.
enum ListProblem {
  /// The name is blank.
  emptyName,

  /// Another list already has this name.
  duplicateName,
}

/// Returned inside `Result.error` when a list change is refused.
class ListException implements Exception {
  const ListException(this.problem);

  final ListProblem problem;

  @override
  String toString() => 'ListException(${problem.name})';
}

/// State for the shopping lists: the main list and any the user added,
/// one shown at a time. For the list shown: what's still to buy, what's in the basket
/// with the prices paid, suggestions from earlier trips, and Finish
/// shopping, which records the trip as one Groceries expense and keeps
/// each price for the price tracker. Reloads when the list, prices,
/// wallets or categories change.
class GroceryListViewModel extends ChangeNotifier {
  GroceryListViewModel({
    required this._groceryRepository,
    required this._transactionRepository,
    required this._categoryRepository,
    required this._walletRepository,
    this._settingsRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _groceryRepository.addListener(_reload);
    _walletRepository.addListener(_reload);
    _categoryRepository.addListener(_reload);
    load = Command0<void>(_load)..execute();
    add = Command1<void, AddItemInput>(_add);
    finish = Command1<void, FinishInput>(_finish);
    saveList = Command1<void, ListInput>(_saveList);
    deleteList = Command1<void, String>(_deleteList);
  }

  final GroceryRepository _groceryRepository;
  final TransactionRepository _transactionRepository;
  final CategoryRepository _categoryRepository;
  final WalletRepository _walletRepository;

  /// For the default wallet; the first wallet without it.
  final SettingsRepository? _settingsRepository;
  final DateTime Function() _clock;

  late final Command0<void> load;
  late final Command1<void, AddItemInput> add;
  late final Command1<void, FinishInput> finish;

  /// Adds a list (and shows it) or renames one.
  late final Command1<void, ListInput> saveList;

  /// Deletes a list with everything on it, then shows the main list.
  late final Command1<void, String> deleteList;

  /// Units offered next to the quantity.
  static const List<String> units = ['kg', 'g', 'L', 'ml', 'pack'];

  /// How many suggestions to show.
  static const int suggestionLimit = 8;

  List<GroceryItem> _all = const [];
  List<ShoppingList> _lists = const [];
  String? _listId;
  List<PriceRecord> _records = const [];
  List<Wallet> _wallets = const [];
  TransactionCategory? _groceries;
  FinishedTrip? _lastTrip;
  bool _loaded = false;
  bool _disposed = false;

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  /// The lists added next to the main one, oldest first.
  List<ShoppingList> get lists => _lists;

  /// The list shown: null for the main list.
  String? get selectedListId => _listId;

  /// The added list shown, or null for the main list.
  ShoppingList? get selectedList =>
      _lists.where((l) => l.id == _listId).firstOrNull;

  /// The name of the list shown.
  String get selectedName => selectedList?.name ?? ShoppingList.mainName;

  /// Shows the list with [id] (null for the main list).
  void selectList(String? id) {
    if (id == _listId) return;
    _listId = id;
    _notify();
  }

  /// Items still to buy on the list with [id] (null for the main list).
  int toBuyCountOn(String? id) =>
      _all.where((i) => i.listId == id && !i.checked).length;

  /// The items on the list shown.
  List<GroceryItem> get _items => [
    for (final i in _all)
      if (i.listId == _listId) i,
  ];

  /// Still to buy, in the order added.
  List<GroceryItem> get toBuy => [
    for (final i in _items)
      if (!i.checked) i,
  ];

  /// Ticked off, in the order added.
  List<GroceryItem> get inBasket => [
    for (final i in _items)
      if (i.checked) i,
  ];

  bool get isEmpty => _loaded && _items.isEmpty;

  /// What the basket's entered prices add up to.
  double get basketTotal => inBasket.fold(0, (sum, i) => sum + (i.price ?? 0));

  /// How many basket items have a price.
  int get pricedCount => inBasket.where((i) => i.price != null).length;

  List<Wallet> get wallets => _wallets;

  /// The wallet Finish shopping picks first.
  String? get defaultWalletId {
    final preferred = _settingsRepository?.defaultWalletId;
    return _wallets.where((w) => w.id == preferred).firstOrNull?.id ??
        _wallets.firstOrNull?.id;
  }

  /// What the last Finish shopping recorded; null after it's read.
  FinishedTrip? takeLastTrip() {
    final trip = _lastTrip;
    _lastTrip = null;
    return trip;
  }

  /// The latest price paid for an item called [name], or null.
  PriceRecord? lastPriceFor(String name) {
    final key = GroceryItem.keyOf(name);
    return _records.where((r) => r.key == key).firstOrNull;
  }

  /// Shops from earlier trips, most visited first.
  List<String> get shops {
    final counts = <String, int>{};
    final names = <String, String>{};
    for (final r in _records) {
      final shop = r.shop.trim();
      if (shop.isEmpty) continue;
      final key = shop.toLowerCase();
      counts[key] = (counts[key] ?? 0) + 1;
      names.putIfAbsent(key, () => shop);
    }
    final keys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [for (final k in keys.take(6)) names[k]!];
  }

  /// Items bought before that aren't on the list, most bought first;
  /// with [query], only those whose name contains it. Each is spelt the
  /// way it was typed most often (the first way, on a tie).
  List<String> suggestions(String query) {
    final q = GroceryItem.keyOf(query);
    final onList = {for (final i in _items) i.key};
    final counts = <String, int>{};
    final spellings = <String, Map<String, int>>{};
    // Oldest first, so the first spelling typed wins a tie.
    for (final r in _records.reversed) {
      final key = r.key;
      if (onList.contains(key) || (q.isNotEmpty && !key.contains(q))) {
        continue;
      }
      counts[key] = (counts[key] ?? 0) + 1;
      final spelt = spellings.putIfAbsent(key, () => {});
      final name = r.itemName.trim();
      spelt[name] = (spelt[name] ?? 0) + 1;
    }
    String spelling(String key) =>
        spellings[key]!.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    final keys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [for (final k in keys.take(suggestionLimit)) spelling(k)];
  }

  String? validateName(String? value) =>
      (value ?? '').trim().isEmpty ? 'What do you need?' : null;

  String? validateTotal(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return basketTotal > 0 ? null : 'Enter what the shopping cost';
    }
    final amount = parseAmount(text);
    if (amount == null || amount <= 0) return 'Enter an amount';
    return null;
  }

  /// Ticks [item] off, or puts it back on the list.
  Future<void> toggle(GroceryItem item) async {
    await _groceryRepository.saveItem(item.copyWith(checked: !item.checked));
  }

  /// Sets what was paid for [item]'s line from [text]; empty clears it.
  Future<void> setPrice(GroceryItem item, String text) async {
    final trimmed = text.trim();
    final price = trimmed.isEmpty ? null : parseAmount(trimmed);
    if (trimmed.isNotEmpty && (price == null || price < 0)) return;
    if (price == item.price) return;
    await _groceryRepository.saveItem(
      item.copyWith(price: price, clearPrice: price == null),
    );
  }

  /// Saves an edited [item].
  Future<void> saveItem(GroceryItem item) async {
    await _groceryRepository.saveItem(item);
  }

  Future<void> remove(GroceryItem item) async {
    await _groceryRepository.removeItems([item.id]);
  }

  /// Takes everything in the basket off the list without recording it.
  Future<void> clearBasket() async {
    await _groceryRepository.removeItems([for (final i in inBasket) i.id]);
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
    final (items, lists, records, wallets, categories) = await (
      _groceryRepository.getItems(),
      _groceryRepository.getLists(),
      _groceryRepository.getPriceRecords(),
      _walletRepository.getWallets(),
      _categoryRepository.getCategories(type: TransactionType.expense),
    ).wait;
    if (lists case Ok(:final value)) {
      _lists = value;
      // The list shown was deleted, e.g. on another phone.
      if (_listId != null && !value.any((l) => l.id == _listId)) {
        _listId = null;
      }
    }
    if (records case Ok(:final value)) _records = value;
    if (wallets case Ok(:final value)) _wallets = value;
    if (categories case Ok(:final value)) {
      _groceries =
          value.where((c) => c.id == groceriesCategoryId).firstOrNull ??
          value.where((c) => c.name == 'Groceries').firstOrNull ??
          value.firstOrNull;
    }
    switch (items) {
      case Ok(:final value):
        _all = value;
        _loaded = true;
        _notify();
        return const Result.ok(null);
      case Error(:final error):
        _notify();
        return Result.error(error);
    }
  }

  /// The category shopping is recorded under.
  static const String groceriesCategoryId = 'c-groceries';

  Future<Result<void>> _add(AddItemInput input) async {
    final name = input.name.trim();
    if (name.isEmpty) return Result.error(Exception('Missing name'));
    final quantity = input.quantity.trim().isEmpty
        ? 1.0
        : parseAmount(input.quantity);
    if (quantity == null || quantity <= 0) {
      return Result.error(Exception('Invalid quantity'));
    }
    // The same item again adds to the line that's already on the list.
    final key = GroceryItem.keyOf(name);
    final unit = (input.unit?.trim().isEmpty ?? true) ? null : input.unit;
    final current = switch (await _groceryRepository.getItems()) {
      Ok(:final value) => value,
      Error() => _all,
    };
    final listId = _listId;
    final existing = current
        .where(
          (i) =>
              i.listId == listId &&
              !i.checked &&
              i.key == key &&
              i.unit == unit,
        )
        .firstOrNull;
    final saved = await _groceryRepository.saveItem(
      existing?.copyWith(quantity: existing.quantity + quantity) ??
          GroceryItem(
            id: '',
            name: name,
            quantity: quantity,
            unit: unit,
            addedAt: _clock(),
            listId: listId,
          ),
    );
    return switch (saved) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _finish(FinishInput input) async {
    final basket = inBasket;
    final category = _groceries;
    if (basket.isEmpty || category == null) {
      return Result.error(Exception('Nothing in the basket'));
    }
    final total = input.total.trim().isEmpty
        ? basketTotal
        : parseAmount(input.total);
    if (total == null || total <= 0) {
      return Result.error(Exception('Invalid total'));
    }
    final shop = input.shop.trim();
    final now = _clock();
    final added = await _transactionRepository.addTransaction(
      TransactionDraft(
        title: shop.isEmpty ? 'Groceries' : shop,
        amount: total,
        category: category,
        date: now,
        note: [for (final i in basket) i.name].join(', '),
        walletId:
            input.walletId ?? defaultWalletId ?? Transaction.defaultWalletId,
      ),
    );
    final String? transactionId;
    switch (added) {
      case Ok(:final value):
        transactionId = value.id;
      case Error(:final error):
        return Result.error(error);
    }
    final priced = [
      for (final i in basket)
        if (i.price != null)
          PriceRecord(
            id: '',
            itemName: i.name.trim(),
            shop: shop,
            price: i.price!,
            quantity: i.quantity,
            unit: i.unit,
            date: now,
            transactionId: transactionId,
          ),
    ];
    final stored = await _groceryRepository.addPriceRecords(priced);
    if (stored case Error(:final error)) return Result.error(error);
    final removed = await _groceryRepository.removeItems([
      for (final i in basket) i.id,
    ]);
    if (removed case Error(:final error)) return Result.error(error);
    _lastTrip = (shop: shop, total: total, prices: priced.length);
    return const Result.ok(null);
  }

  /// Form validator for a list's name.
  String? validateListName(String? value) =>
      (value ?? '').trim().isEmpty ? 'Give the list a name' : null;

  /// What to tell the user when saving a list fails.
  static String listMessageFor(Object? error) => switch (error) {
    ListException(problem: ListProblem.emptyName) => 'Give the list a name.',
    ListException(problem: ListProblem.duplicateName) =>
      'You already have a list with that name.',
    _ => "Couldn't save. Please try again.",
  };

  Future<Result<void>> _saveList(ListInput input) async {
    final name = input.name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) {
      return const Result.error(ListException(ListProblem.emptyName));
    }
    final key = name.toLowerCase();
    final taken =
        key == ShoppingList.mainName.toLowerCase() ||
        _lists.any(
          (l) => l.id != input.list?.id && l.name.toLowerCase() == key,
        );
    if (taken) {
      return const Result.error(ListException(ListProblem.duplicateName));
    }
    final saved = await _groceryRepository.saveList(
      input.list?.copyWith(name: name) ??
          ShoppingList(id: '', name: name, createdAt: _clock()),
    );
    switch (saved) {
      case Ok(:final value):
        if (input.list == null) {
          _listId = value.id;
          _notify();
        }
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  Future<Result<void>> _deleteList(String id) async {
    final result = await _groceryRepository.deleteList(id);
    if (result case Ok()) {
      if (_listId == id) _listId = null;
      _notify();
    }
    return result;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _groceryRepository.removeListener(_reload);
    _walletRepository.removeListener(_reload);
    _categoryRepository.removeListener(_reload);
    load.dispose();
    add.dispose();
    finish.dispose();
    saveList.dispose();
    deleteList.dispose();
    super.dispose();
  }
}
