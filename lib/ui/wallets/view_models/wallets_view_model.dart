import 'package:flutter/foundation.dart';

import '../../../data/repositories/category/category_repository.dart';
import '../../../data/repositories/settings/settings_repository.dart';
import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../data/repositories/wallet/wallet_repository.dart';
import '../../../domain/models/carry_over.dart';
import '../../../domain/models/money_message.dart';
import '../../../domain/models/pay_cycle.dart';
import '../../../domain/models/transaction.dart';
import '../../../domain/models/transaction_category.dart';
import '../../../domain/models/transaction_draft.dart';
import '../../../domain/models/transfer.dart';
import '../../../domain/models/wallet.dart';
import '../../../domain/models/wallet_balances.dart';
import '../../../domain/models/wallet_spending.dart';
import '../../../utils/command.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';

/// What the wallet sheet submits. [wallet] is null when adding.
typedef WalletInput = ({
  Wallet? wallet,
  String name,
  WalletKind kind,
  String openingBalance,
});

/// What the transfer sheet submits.
typedef TransferInput = ({
  String fromWalletId,
  String toWalletId,
  String amount,
  String fee,
  String note,
});

/// A transfer with its wallets' names, for the list.
typedef TransferEntry = ({Transfer transfer, String from, String to});

/// What the transfer sheet starts with, e.g. read from a cash withdrawal
/// message. Null values keep the sheet's defaults.
typedef TransferPrefill = ({
  String? fromWalletId,
  String? toWalletId,
  double? amount,
  double? fee,
  String? note,
});

/// State for the Wallets page: each wallet's balance and what was spent
/// from it this pay cycle (charges too), the total, what the last cycle
/// carried over, recent transfers, and
/// adding wallets and moving money between them. Reloads when wallets,
/// transactions or the payday change.
class WalletsViewModel extends ChangeNotifier {
  WalletsViewModel({
    required this._walletRepository,
    required this._transactionRepository,
    required this._categoryRepository,
    this._settingsRepository,
    DateTime Function()? clock,
    this.recentTransferLimit = 6,
  }) : _clock = clock ?? DateTime.now {
    _walletRepository.addListener(_onDataChanged);
    _transactionRepository.addListener(_onDataChanged);
    _settingsRepository?.addListener(_onDataChanged);
    load = Command0<void>(_load)..execute();
    saveWallet = Command1<void, WalletInput>(_saveWallet);
    transfer = Command1<void, TransferInput>(_transfer);
  }

  final WalletRepository _walletRepository;
  final TransactionRepository _transactionRepository;
  final CategoryRepository _categoryRepository;

  /// For the payday the spending runs from; calendar months without it.
  final SettingsRepository? _settingsRepository;
  final DateTime Function() _clock;

  /// How many transfers the page lists.
  final int recentTransferLimit;

  late final Command0<void> load;
  late final Command1<void, WalletInput> saveWallet;
  late final Command1<void, TransferInput> transfer;

  /// The category charges are recorded under.
  static const String feesCategoryId = 'c-fees';

  List<WalletBalance> _balances = const [];
  Wallet? _savings;
  List<TransferEntry> _transfers = const [];
  Map<String, WalletSpending> _spending = const {};
  CarryOver? _carryOver;
  TransactionCategory? _feesCategory;
  bool _loaded = false;
  bool _disposed = false;

  List<WalletBalance> get balances => _balances;

  double get total => WalletBalance.total(_balances);

  /// The everyday wallets (the savings wallet is kept apart).
  List<Wallet> get wallets => [for (final b in _balances) b.wallet];

  /// The locked savings wallet, once the user has set one up. Its balance
  /// stays out of this page.
  Wallet? get savingsWallet => _savings;

  /// Where money can be moved: every wallet, savings last.
  List<Wallet> get transferTargets => [...wallets, ?_savings];

  /// The pay cycle the spending covers (today's).
  PayCycle get cycle =>
      PayCycle.containing(_clock(), _settingsRepository?.payday ?? 1);

  /// What went out of [walletId] this cycle.
  WalletSpending spendingOf(String walletId) =>
      _spending[walletId] ?? WalletSpending.none;

  /// Spent from all wallets this cycle.
  double get cycleSpent => _spending.values.fold(0, (sum, s) => sum + s.spent);

  /// Spent on charges from all wallets this cycle.
  double get cycleFees => _spending.values.fold(0, (sum, s) => sum + s.fees);

  /// [walletId]'s part of [cycleSpent], 0 to 1.
  double shareOf(String walletId) {
    final total = cycleSpent;
    return total <= 0 ? 0 : spendingOf(walletId).spent / total;
  }

  /// What was still held when this cycle started, or null when nothing
  /// was recorded before it.
  CarryOver? get carryOver => _carryOver;

  /// The most recent transfers, newest first.
  List<TransferEntry> get recentTransfers => _transfers;

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  /// Moving money needs at least two wallets (savings counts).
  bool get canTransfer => transferTargets.length >= 2;

  /// The transfer [message] describes: from the wallet it came from (by
  /// name, else by kind) to Cash for a withdrawal, with its amount and
  /// charge.
  TransferPrefill prefillFor(MoneyMessage message) {
    final everyday = wallets;
    final provider = message.provider?.toLowerCase();
    bool named(Wallet w) {
      final name = w.name.toLowerCase();
      return provider != null &&
          (name.contains(provider) || provider.contains(name));
    }

    final from =
        everyday.where(named).firstOrNull ??
        everyday.where((w) => w.kind == message.providerKind).firstOrNull;
    final to = everyday
        .where((w) => w.kind == WalletKind.cash && w.id != from?.id)
        .firstOrNull;
    final provided = message.provider;
    return (
      fromWalletId: from?.id,
      toWalletId: to?.id,
      amount: message.amount,
      fee: message.fee,
      note: provided == null ? null : '$provided withdrawal',
    );
  }

  String? validateName(String? value) =>
      (value ?? '').trim().isEmpty ? 'Give the wallet a name' : null;

  String? validateOpeningBalance(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    return parseAmount(value!) == null ? 'Enter an amount' : null;
  }

  String? validateTransferAmount(String? value) {
    final amount = parseAmount(value ?? '');
    if (amount == null) return 'Enter an amount';
    if (amount <= 0) return 'Amount must be more than zero';
    return null;
  }

  String? validateFee(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    final fee = parseAmount(value!);
    if (fee == null || fee < 0) return 'Enter the charge, or leave it blank';
    return null;
  }

  void _onDataChanged() {
    if (!_disposed) load.execute();
  }

  Future<Result<void>> _load() async {
    final results = await (
      _walletRepository.getWallets(includeSavings: true),
      _transactionRepository.getTransactions(),
      _walletRepository.getTransfers(),
      _categoryRepository.getCategories(type: TransactionType.expense),
    ).wait;
    switch (results) {
      case (
        Ok(value: final all),
        Ok(value: final transactions),
        Ok(value: final transfers),
        Ok(value: final categories),
      ):
        _savings = all.where((w) => w.isSavings).firstOrNull;
        final wallets = [
          for (final w in all)
            if (!w.isSavings) w,
        ];
        _balances = WalletBalance.compute(wallets, transactions, transfers);
        final names = {for (final w in wallets) w.id: w.name};
        final savingsId = _savings?.id;
        // Money moved in or out of savings shows on the Savings page only.
        final everyday = transfers.where(
          (t) => t.fromWalletId != savingsId && t.toWalletId != savingsId,
        );
        _transfers = [
          for (final t in everyday.take(recentTransferLimit))
            (
              transfer: t,
              from: names[t.fromWalletId] ?? 'Removed wallet',
              to: names[t.toWalletId] ?? 'Removed wallet',
            ),
        ];
        _feesCategory = categories
            .where((c) => c.id == feesCategoryId)
            .firstOrNull;
        final cycle = this.cycle;
        _spending = WalletSpending.compute(
          transactions,
          start: cycle.start,
          end: cycle.end,
          feesCategoryName: _feesCategory?.name,
        );
        _carryOver = CarryOver.compute(
          cycle: cycle,
          wallets: wallets,
          transactions: transactions,
          transfers: transfers,
        );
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

  Future<Result<void>> _saveWallet(WalletInput input) async {
    final name = input.name.trim();
    if (name.isEmpty) return Result.error(Exception('Missing name'));
    final opening = input.openingBalance.trim().isEmpty
        ? 0.0
        : parseAmount(input.openingBalance);
    if (opening == null) return Result.error(Exception('Invalid balance'));
    final wallet =
        input.wallet?.copyWith(
          name: name,
          kind: input.kind,
          openingBalance: opening,
        ) ??
        Wallet(id: '', name: name, kind: input.kind, openingBalance: opening);
    final result = await _walletRepository.saveWallet(wallet);
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  /// Saves the transfer, then the charge (if any) as a Fees & charges
  /// expense from the sending wallet.
  Future<Result<void>> _transfer(TransferInput input) async {
    final amount = parseAmount(input.amount);
    final fee = input.fee.trim().isEmpty ? 0.0 : parseAmount(input.fee);
    if (amount == null || amount <= 0 || fee == null || fee < 0) {
      return Result.error(Exception('Invalid amount'));
    }
    if (input.fromWalletId == input.toWalletId) {
      return Result.error(Exception('Pick two different wallets'));
    }
    final now = _clock();
    final note = input.note.trim();
    final saved = await _walletRepository.addTransfer(
      Transfer(
        id: '',
        fromWalletId: input.fromWalletId,
        toWalletId: input.toWalletId,
        amount: amount,
        date: now,
        note: note.isEmpty ? null : note,
      ),
    );
    if (saved case Error(:final error)) return Result.error(error);

    final category = _feesCategory;
    if (fee > 0 && category != null) {
      final charged = await _transactionRepository.addTransaction(
        TransactionDraft(
          title: 'Transfer charge',
          amount: fee,
          category: category,
          date: now,
          walletId: input.fromWalletId,
        ),
      );
      if (charged case Error(:final error)) return Result.error(error);
    }
    return const Result.ok(null);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _walletRepository.removeListener(_onDataChanged);
    _transactionRepository.removeListener(_onDataChanged);
    _settingsRepository?.removeListener(_onDataChanged);
    load.dispose();
    saveWallet.dispose();
    transfer.dispose();
    super.dispose();
  }
}
