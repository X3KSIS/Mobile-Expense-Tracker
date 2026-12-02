import 'package:flutter/foundation.dart';

import '../../../data/repositories/app_lock/app_lock_repository.dart';
import '../../../data/repositories/category/category_repository.dart';
import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../data/repositories/wallet/wallet_repository.dart';
import '../../../data/repositories/wishlist/wishlist_repository.dart';
import '../../../domain/models/transaction.dart';
import '../../../domain/models/transaction_category.dart';
import '../../../domain/models/transaction_draft.dart';
import '../../../domain/models/wallet.dart';
import '../../../domain/models/wallet_balances.dart';
import '../../../domain/models/wish_item.dart';
import '../../../utils/command.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';

/// What the wishlist item sheet submits. [item] is null when adding.
typedef WishInput = ({
  WishItem? item,
  String name,
  String price,
  String icon,
  String note,
});

/// What "I bought it" submits: what was paid, from which wallet, filed
/// under which category.
typedef PurchaseInput = ({
  WishItem item,
  String amount,
  String walletId,
  TransactionCategory category,
});

/// State for the wishlist: things the user is saving up for, how close
/// the savings wallet gets them (shown only after unlocking it), and
/// recording a purchase as an expense.
class WishlistViewModel extends ChangeNotifier {
  WishlistViewModel({
    required this._wishlistRepository,
    required this._walletRepository,
    required this._transactionRepository,
    required this._categoryRepository,
    required this._appLockRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _wishlistRepository.addListener(_onDataChanged);
    _walletRepository.addListener(_onDataChanged);
    _transactionRepository.addListener(_onDataChanged);
    load = Command0<void>(_load)..execute();
    save = Command1<void, WishInput>(_save);
    delete = Command1<void, String>(_wishlistRepository.deleteItem);
    unlock = Command0<void>(_unlock);
    buy = Command1<void, PurchaseInput>(_buy);
  }

  final WishlistRepository _wishlistRepository;
  final WalletRepository _walletRepository;
  final TransactionRepository _transactionRepository;
  final CategoryRepository _categoryRepository;
  final AppLockRepository _appLockRepository;
  final DateTime Function() _clock;

  late final Command0<void> load;
  late final Command1<void, WishInput> save;
  late final Command1<void, String> delete;

  /// Opens the savings figures with the fingerprint or screen lock.
  late final Command0<void> unlock;

  /// Records the purchase as an expense and ticks the item off. Paying
  /// from savings asks for the lock first when it isn't open.
  late final Command1<void, PurchaseInput> buy;

  List<WishItem> _wanted = const [];
  List<WishItem> _bought = const [];
  List<Wallet> _wallets = const [];
  List<TransactionCategory> _categories = const [];
  Wallet? _savings;
  double _saved = 0;
  bool _unlocked = false;
  bool _loaded = false;
  bool _disposed = false;

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  /// Still wanted, in the order they were added.
  List<WishItem> get wanted => _wanted;

  /// Bought already, most recent first.
  List<WishItem> get bought => _bought;

  bool get isEmpty => _loaded && _wanted.isEmpty && _bought.isEmpty;

  /// Whether a savings wallet is set up.
  bool get hasSavings => _savings != null;

  /// Whether savings figures may show.
  bool get isUnlocked => _unlocked && hasSavings;

  /// What savings holds; only shown while [isUnlocked].
  double get saved => _saved;

  /// The price of everything still wanted.
  double get total => _wanted.fold(0, (sum, i) => sum + i.price);

  /// Where a purchase can be paid from: every wallet, savings last.
  List<Wallet> get wallets => [..._wallets, ?_savings];

  /// The savings wallet's id, if set up.
  String? get savingsId => _savings?.id;

  /// Expense categories to file a purchase under.
  List<TransactionCategory> get categories => _categories;

  /// The category a purchase starts under: one whose icon matches the
  /// item's, else Other, else the first.
  TransactionCategory? defaultCategoryFor(WishItem item) =>
      _categories.where((c) => c.icon == item.icon).firstOrNull ??
      _categories.where((c) => c.id == 'c-other-expense').firstOrNull ??
      _categories.firstOrNull;

  /// What is still needed for [item] after savings, 0 when covered.
  double toGo(WishItem item) => item.price > _saved ? item.price - _saved : 0;

  String? validateName(String? value) =>
      (value ?? '').trim().isEmpty ? 'What do you want to buy?' : null;

  String? validatePrice(String? value) {
    final price = parseAmount(value ?? '');
    if (price == null) return 'Enter the price';
    if (price <= 0) return 'The price must be more than zero';
    return null;
  }

  /// What to tell the user when unlocking fails, or null when the prompt
  /// was just closed.
  static String? unlockMessageFor(Object? error) => switch (error) {
    AppLockException(problem: AppLockProblem.cancelled) => null,
    AppLockException(problem: AppLockProblem.noScreenLock) =>
      'Set a fingerprint or screen lock on your phone first.',
    AppLockException(problem: AppLockProblem.lockedOut) =>
      'Too many tries. Wait a moment, then try again.',
    _ => "That didn't work. Try again.",
  };

  /// Hides the savings figures again, e.g. when the app leaves the screen.
  void lock() {
    if (!_unlocked || unlock.running || buy.running) return;
    _unlocked = false;
    _notify();
  }

  bool _reloadAgain = false;

  /// Reloads, or, when a load is already running (it may have read the
  /// data before this change), loads once more after it.
  void _onDataChanged() {
    if (_disposed) return;
    if (load.running) {
      _reloadAgain = true;
      return;
    }
    load.execute().then((_) {
      if (_reloadAgain && !_disposed) {
        _reloadAgain = false;
        _onDataChanged();
      }
    });
  }

  Future<Result<void>> _load() async {
    final results = await (
      _wishlistRepository.getItems(),
      _walletRepository.getWallets(includeSavings: true),
      _transactionRepository.getTransactions(),
      _walletRepository.getTransfers(),
      _categoryRepository.getCategories(type: TransactionType.expense),
    ).wait;
    switch (results) {
      case (
        Ok(value: final items),
        Ok(value: final all),
        Ok(value: final transactions),
        Ok(value: final transfers),
        Ok(value: final categories),
      ):
        _wanted = [
          for (final i in items)
            if (!i.isBought) i,
        ];
        _bought = [
          for (final i in items)
            if (i.isBought) i,
        ]..sort((a, b) => b.boughtAt!.compareTo(a.boughtAt!));
        final savings = all.where((w) => w.isSavings).firstOrNull;
        _savings = savings;
        _wallets = [
          for (final w in all)
            if (!w.isSavings) w,
        ];
        _saved = savings == null
            ? 0
            : WalletBalance.compute(
                [savings],
                transactions,
                transfers,
              ).single.balance;
        _categories = categories;
        _loaded = true;
        _notify();
        return const Result.ok(null);
      case (Error(:final error), _, _, _, _) ||
          (_, Error(:final error), _, _, _) ||
          (_, _, Error(:final error), _, _) ||
          (_, _, _, Error(:final error), _) ||
          (_, _, _, _, Error(:final error)):
        _notify();
        return Result.error(error);
    }
  }

  Future<Result<void>> _save(WishInput input) async {
    final name = input.name.trim();
    final price = parseAmount(input.price);
    if (name.isEmpty || price == null || price <= 0) {
      return Result.error(Exception('Invalid item'));
    }
    final note = input.note.trim();
    final existing = input.item;
    final item =
        existing?.copyWith(
          name: name,
          price: price,
          icon: input.icon,
          note: note.isEmpty ? null : note,
          clearNote: note.isEmpty,
        ) ??
        WishItem(
          id: '',
          name: name,
          price: price,
          icon: input.icon,
          note: note.isEmpty ? null : note,
          addedAt: _clock(),
        );
    final result = await _wishlistRepository.saveItem(item);
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _unlock() async {
    final result = await _appLockRepository.confirm();
    if (result case Ok()) {
      _unlocked = true;
      _notify();
    }
    return result;
  }

  Future<Result<void>> _buy(PurchaseInput input) async {
    final amount = parseAmount(input.amount);
    if (amount == null || amount <= 0) {
      return Result.error(Exception('Invalid amount'));
    }
    if (input.walletId == savingsId && !_unlocked) {
      final unlocked = await _unlock();
      if (unlocked case Error(:final error)) return Result.error(error);
    }
    final now = _clock();
    final spent = await _transactionRepository.addTransaction(
      TransactionDraft(
        title: input.item.name,
        amount: amount,
        category: input.category,
        date: now,
        walletId: input.walletId,
        note: 'From your wishlist',
      ),
    );
    switch (spent) {
      case Ok(value: final transaction):
        final ticked = await _wishlistRepository.saveItem(
          input.item.copyWith(boughtAt: now, transactionId: transaction.id),
        );
        return switch (ticked) {
          Ok() => const Result.ok(null),
          Error(:final error) => Result.error(error),
        };
      case Error(:final error):
        return Result.error(error);
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _wishlistRepository.removeListener(_onDataChanged);
    _walletRepository.removeListener(_onDataChanged);
    _transactionRepository.removeListener(_onDataChanged);
    load.dispose();
    save.dispose();
    delete.dispose();
    unlock.dispose();
    buy.dispose();
    super.dispose();
  }
}
