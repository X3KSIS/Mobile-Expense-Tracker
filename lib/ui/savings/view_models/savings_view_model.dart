import 'package:flutter/foundation.dart';

import '../../../data/repositories/app_lock/app_lock_repository.dart';
import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../data/repositories/wallet/wallet_repository.dart';
import '../../../data/repositories/wishlist/wishlist_repository.dart';
import '../../../domain/models/transfer.dart';
import '../../../domain/models/wallet.dart';
import '../../../domain/models/wallet_balances.dart';
import '../../../domain/models/wish_item.dart';
import '../../../utils/command.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';

/// What the add money / take out sheet submits. [into] is true when the
/// money goes into savings from [walletId], false when it comes out to it.
typedef SavingsMoveInput = ({
  bool into,
  String walletId,
  String amount,
  String note,
});

/// One line of the savings history: money moved in or out, or spent from
/// savings. [amount] is positive for money in.
typedef SavingsEntry = ({
  DateTime date,
  String title,
  String? note,
  double amount,
});

/// Thrown inside `Result.error` when savings can't be set up.
class SavingsSetupException implements Exception {
  const SavingsSetupException();

  @override
  String toString() => 'SavingsSetupException(no screen lock)';
}

/// State for the Savings page: the locked savings wallet, opened with the
/// phone's fingerprint or screen lock. Shows its balance, money moved in
/// and out, and how far it goes towards the wishlist. Also sets the
/// wallet up the first time.
///
/// It starts locked every time the page opens, and locks again when the
/// app leaves the screen ([lock]).
class SavingsViewModel extends ChangeNotifier {
  SavingsViewModel({
    required this._walletRepository,
    required this._transactionRepository,
    required this._appLockRepository,
    required this._wishlistRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _walletRepository.addListener(_onDataChanged);
    _transactionRepository.addListener(_onDataChanged);
    _wishlistRepository.addListener(_onDataChanged);
    load = Command0<void>(_load)..execute();
    unlock = Command0<void>(_unlock);
    setUp = Command1<void, String>(_setUp);
    move = Command1<void, SavingsMoveInput>(_move);
  }

  final WalletRepository _walletRepository;
  final TransactionRepository _transactionRepository;
  final AppLockRepository _appLockRepository;
  final WishlistRepository _wishlistRepository;
  final DateTime Function() _clock;

  late final Command0<void> load;

  /// Asks for the fingerprint or screen lock and opens savings.
  late final Command0<void> unlock;

  /// Creates the savings wallet with the opening balance typed, after
  /// checking the phone can lock it.
  late final Command1<void, String> setUp;

  /// Moves money into or out of savings.
  late final Command1<void, SavingsMoveInput> move;

  Wallet? _savings;
  List<Wallet> _wallets = const [];
  double _balance = 0;
  List<SavingsEntry> _history = const [];
  List<WishItem> _wanted = const [];
  bool _unlocked = false;
  bool _loaded = false;
  bool _disposed = false;

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  /// Whether the user has set up a savings wallet.
  bool get isSetUp => _savings != null;

  /// Whether the balance and history may show.
  bool get isUnlocked => _unlocked && isSetUp;

  /// What savings holds now. Only meaningful while [isUnlocked].
  double get balance => _balance;

  /// The everyday wallets money can come from or go to.
  List<Wallet> get wallets => _wallets;

  /// Money in and out, newest first.
  List<SavingsEntry> get history => _history;

  /// Wishlist items not bought yet.
  List<WishItem> get wanted => _wanted;

  /// Wishlist items the savings already covers in full.
  int get affordableCount => _wanted.where((i) => i.price <= _balance).length;

  /// The total price of everything still wanted.
  double get wishlistTotal => _wanted.fold(0, (sum, i) => sum + i.price);

  /// Covers savings again, e.g. when the app leaves the screen. Ignored
  /// while the fingerprint prompt itself is showing.
  void lock() {
    if (!_unlocked || unlock.running || setUp.running) return;
    _unlocked = false;
    _notify();
  }

  /// What to tell the user when unlocking or setting up fails, or null
  /// when there is nothing to say (the prompt was closed).
  static String? messageFor(Object? error) => switch (error) {
    AppLockException(problem: AppLockProblem.cancelled) => null,
    AppLockException(problem: AppLockProblem.noScreenLock) ||
    SavingsSetupException() =>
      'Set a fingerprint or screen lock on your phone first: savings opens '
          'only with it.',
    AppLockException(problem: AppLockProblem.lockedOut) =>
      'Too many tries. Wait a moment, then try again.',
    AppLockException() => "That didn't work. Try again.",
    _ => "Couldn't do that. Please try again.",
  };

  String? validateAmount(String? value) {
    final amount = parseAmount(value ?? '');
    if (amount == null) return 'Enter an amount';
    if (amount <= 0) return 'Amount must be more than zero';
    return null;
  }

  String? validateOpeningBalance(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    final amount = parseAmount(value!);
    if (amount == null || amount < 0) return 'Enter an amount, or leave it';
    return null;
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
      _walletRepository.getWallets(includeSavings: true),
      _transactionRepository.getTransactions(),
      _walletRepository.getTransfers(),
      _wishlistRepository.getItems(),
    ).wait;
    switch (results) {
      case (
        Ok(value: final all),
        Ok(value: final transactions),
        Ok(value: final transfers),
        Ok(value: final items),
      ):
        final savings = all.where((w) => w.isSavings).firstOrNull;
        _savings = savings;
        _wallets = [
          for (final w in all)
            if (!w.isSavings) w,
        ];
        _wanted = [
          for (final i in items)
            if (!i.isBought) i,
        ];
        if (savings == null) {
          _balance = 0;
          _history = const [];
        } else {
          _balance = WalletBalance.compute(
            [savings],
            transactions,
            transfers,
          ).single.balance;
          final names = {for (final w in all) w.id: w.name};
          _history = [
            for (final t in transfers) ?_entryFor(t, savings.id, names),
            for (final t in transactions)
              if (t.walletId == savings.id)
                (
                  date: t.date,
                  title: t.title,
                  note: t.categoryName,
                  amount: t.signedAmount,
                ),
          ]..sort((a, b) => b.date.compareTo(a.date));
        }
        _loaded = true;
        _notify();
        return const Result.ok(null);
      case (Error(:final error), _, _, _) ||
          (_, Error(:final error), _, _) ||
          (_, _, Error(:final error), _) ||
          (_, _, _, Error(:final error)):
        _notify();
        return Result.error(error);
    }
  }

  static SavingsEntry? _entryFor(
    Transfer t,
    String savingsId,
    Map<String, String> names,
  ) {
    if (t.toWalletId == savingsId) {
      return (
        date: t.date,
        title: 'From ${names[t.fromWalletId] ?? 'a removed wallet'}',
        note: t.note,
        amount: t.amount,
      );
    }
    if (t.fromWalletId == savingsId) {
      return (
        date: t.date,
        title: 'To ${names[t.toWalletId] ?? 'a removed wallet'}',
        note: t.note,
        amount: -t.amount,
      );
    }
    return null;
  }

  Future<Result<void>> _unlock() async {
    final result = await _appLockRepository.confirm();
    if (result case Ok()) {
      _unlocked = true;
      _notify();
    }
    return result;
  }

  Future<Result<void>> _setUp(String openingBalance) async {
    final opening = openingBalance.trim().isEmpty
        ? 0.0
        : parseAmount(openingBalance);
    if (opening == null || opening < 0) {
      return Result.error(Exception('Invalid balance'));
    }
    if (!await _appLockRepository.isAvailable()) {
      return const Result.error(SavingsSetupException());
    }
    // Proves the lock works before anything goes behind it.
    final confirmed = await _appLockRepository.confirm();
    if (confirmed case Error(:final error)) return Result.error(error);
    final saved = await _walletRepository.saveWallet(
      Wallet(
        id: '',
        name: 'Savings',
        kind: WalletKind.savings,
        openingBalance: opening,
      ),
    );
    switch (saved) {
      case Ok(:final value):
        _savings = value;
        _unlocked = true;
        _notify();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  Future<Result<void>> _move(SavingsMoveInput input) async {
    final savings = _savings;
    if (savings == null || !_unlocked) {
      return Result.error(Exception('Savings is locked'));
    }
    final amount = parseAmount(input.amount);
    if (amount == null || amount <= 0) {
      return Result.error(Exception('Invalid amount'));
    }
    final note = input.note.trim();
    final saved = await _walletRepository.addTransfer(
      Transfer(
        id: '',
        fromWalletId: input.into ? input.walletId : savings.id,
        toWalletId: input.into ? savings.id : input.walletId,
        amount: amount,
        date: _clock(),
        note: note.isEmpty ? null : note,
      ),
    );
    return switch (saved) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _walletRepository.removeListener(_onDataChanged);
    _transactionRepository.removeListener(_onDataChanged);
    _wishlistRepository.removeListener(_onDataChanged);
    load.dispose();
    unlock.dispose();
    setUp.dispose();
    move.dispose();
    super.dispose();
  }
}
