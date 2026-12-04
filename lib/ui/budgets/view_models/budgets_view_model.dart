import 'package:flutter/foundation.dart';

import '../../../data/repositories/budget/budget_repository.dart';
import '../../../data/repositories/category/category_repository.dart';
import '../../../data/repositories/settings/settings_repository.dart';
import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../domain/models/budget.dart';
import '../../../domain/models/budget_progress.dart';
import '../../../domain/models/pay_cycle.dart';
import '../../../domain/models/transaction.dart';
import '../../../domain/models/transaction_category.dart';
import '../../../domain/models/transaction_draft.dart';
import '../../../utils/command.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';

/// What the budget sheet submits. [budget] is null when adding. [name]
/// and [icon] name the budget: an expense category of that name is used
/// (or created), so spending under it counts towards the budget.
typedef BudgetInput = ({
  Budget? budget,
  String name,
  String icon,
  String limit,

  /// Whether what is left carries into the next pay cycle.
  bool rollover,

  /// Paid in one go each cycle (rent, subscriptions): paid or not paid,
  /// never spread per day. A fixed budget doesn't carry over.
  bool fixed,
});

/// Why a budget change was refused.
enum BudgetProblem {
  /// The name is blank.
  emptyName,

  /// Another budget already has this name.
  duplicateName,

  /// Renaming would clash with another category of that name.
  categoryTaken,

  /// Money was spent against it this cycle, so it can't be deleted.
  inUse,
}

/// Returned inside `Result.error` when a budget change is refused.
class BudgetException implements Exception {
  const BudgetException(this.problem);

  final BudgetProblem problem;

  @override
  String toString() => 'BudgetException(${problem.name})';
}

/// A category without a budget that money goes to: what was spent on it
/// this cycle and a suggested limit.
typedef BudgetSuggestion = ({
  TransactionCategory category,
  double spent,
  double suggested,
});

/// State for the Budgets tab: this pay cycle's progress for each budget
/// (a calendar month when payday is the 1st), plus adding, editing,
/// deleting and reordering budgets. Reloads when budgets, transactions or
/// the payday change.
class BudgetsViewModel extends ChangeNotifier {
  BudgetsViewModel({
    required this._budgetRepository,
    required this._transactionRepository,
    required this._categoryRepository,
    required this._settingsRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _budgetRepository.addListener(_onDataChanged);
    _transactionRepository.addListener(_onDataChanged);
    _settingsRepository.addListener(_onDataChanged);
    load = Command0<void>(_load)..execute();
    save = Command1<void, BudgetInput>(_save);
    delete = Command1<void, String>(_delete);
    reorder = Command1<void, (int, int)>(_reorder);
    markPaid = Command1<void, BudgetProgress>(_markPaid);
  }

  final BudgetRepository _budgetRepository;
  final TransactionRepository _transactionRepository;
  final CategoryRepository _categoryRepository;
  final SettingsRepository _settingsRepository;
  final DateTime Function() _clock;

  late final Command0<void> load;
  late final Command1<void, BudgetInput> save;
  late final Command1<void, String> delete;

  /// Moves the budget at the first index so it ends up at the second.
  /// The new order shows straight away and is then saved.
  late final Command1<void, (int, int)> reorder;

  /// Records what is still to pay on a fixed budget (rent, a subscription)
  /// as an expense today, from the default wallet, so it shows as paid.
  late final Command1<void, BudgetProgress> markPaid;

  List<BudgetProgress> _progress = const [];
  List<TransactionCategory> _expenseCategories = const [];
  List<Transaction> _transactions = const [];
  bool _loaded = false;
  bool _disposed = false;

  /// Budgets with this month's spending, in the user's order.
  List<BudgetProgress> get progress => _progress;

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  bool get isEmpty => _loaded && _progress.isEmpty;

  /// The pay cycle budgets are measured over.
  PayCycle get cycle =>
      PayCycle.containing(_clock(), _settingsRepository.payday);

  /// Any date in the current cycle.
  DateTime get month => _clock();

  /// Days left until the next payday (or month end), including today.
  int get daysLeft => cycle.daysLeft(_clock());

  /// How much can still be spent each day for the rest of the month
  /// without going over [progress]'s limit.
  double dailyAllowance(BudgetProgress progress) =>
      progress.remaining / daysLeft;

  /// Average spent per day so far this cycle.
  double dailyAverage(BudgetProgress progress) =>
      progress.spent / cycle.daysElapsed(_clock());

  /// How far through the pay cycle today is, from just above 0 to 1.
  double get cycleFraction => cycle.daysElapsed(_clock()) / cycle.lengthInDays;

  /// What [progress] would have spent by today at an even pace through
  /// the cycle.
  double plannedByToday(BudgetProgress progress) =>
      progress.limit * cycleFraction;

  /// Budgets spent day by day: those not paid in one go.
  Iterable<BudgetProgress> get _dayToDay => _progress.where((p) => !p.isFixed);

  /// What can be spent each day across the day-to-day budgets until
  /// payday. Fixed ones (rent, subscriptions) are paid in one go, so they
  /// aren't spread per day.
  double get safePerDay =>
      _dayToDay.fold<double>(0, (sum, p) => sum + p.remaining) / daysLeft;

  /// Whether any budget is spent day by day, so a per-day figure means
  /// something.
  bool get hasDayToDay => _dayToDay.isNotEmpty;

  /// Still to pay this cycle on the fixed budgets.
  double get fixedToPay => _progress.fold(0, (sum, p) => sum + p.toPay);

  /// Budgets near or over their limit.
  int get attentionCount => _progress.where((p) => p.needsAttention).length;

  /// Spent this cycle on categories without a budget.
  double get unbudgetedSpent {
    final budgeted = {for (final p in _progress) p.budget.categoryName};
    final c = cycle;
    return _transactions
        .where(
          (t) =>
              !t.isIncome &&
              c.contains(t.date) &&
              !budgeted.contains(t.categoryName),
        )
        .fold(0, (sum, t) => sum + t.amount);
  }

  /// Up to [limit] categories without a budget that money goes to, most
  /// first, each with a suggested limit: last cycle's spending (or this
  /// cycle's so far), rounded up.
  List<BudgetSuggestion> suggestions({int limit = 3}) {
    final c = cycle;
    final last = PayCycle.containing(
      c.start.subtract(const Duration(days: 1)),
      c.start.day,
    );
    final found = <BudgetSuggestion>[];
    for (final category in availableCategories) {
      var now = 0.0;
      var before = 0.0;
      for (final t in _transactions) {
        if (t.isIncome || t.categoryName != category.name) continue;
        if (c.contains(t.date)) now += t.amount;
        if (last.contains(t.date)) before += t.amount;
      }
      if (now <= 0 && before <= 0) continue;
      found.add((
        category: category,
        spent: now,
        suggested: roundUpLimit(before > 0 ? before : now),
      ));
    }
    found.sort((a, b) => b.spent.compareTo(a.spent));
    return found.take(limit).toList(growable: false);
  }

  /// Rounds [amount] up to a tidy limit: the next 50 below 1,000, the next
  /// 100 above.
  static double roundUpLimit(double amount) {
    final step = amount < 1000 ? 50 : 100;
    return (amount / step).ceil() * step.toDouble();
  }

  double get totalLimit => _progress.fold(0, (sum, p) => sum + p.limit);

  double get totalSpent => _progress.fold(0, (sum, p) => sum + p.spent);

  double get totalRemaining =>
      totalSpent >= totalLimit ? 0 : totalLimit - totalSpent;

  double get totalPercentUsed => totalLimit <= 0 ? 0 : totalSpent / totalLimit;

  /// How many budgets are over their limit.
  int get overCount => _progress.where((p) => p.isOverLimit).length;

  /// Expense categories that do not have a budget yet.
  List<TransactionCategory> get availableCategories {
    final taken = {for (final p in _progress) p.budget.categoryName};
    return _expenseCategories
        .where((c) => !taken.contains(c.name))
        .toList(growable: false);
  }

  /// Whether the budget can be deleted: only when nothing was spent
  /// against it this cycle.
  bool canDelete(BudgetProgress progress) => progress.spent <= 0;

  /// This cycle's progress for the budget with [id], if loaded.
  BudgetProgress? progressOf(String id) =>
      _progress.where((p) => p.budget.id == id).firstOrNull;

  /// The expense category called [name] (any case), if there is one.
  TransactionCategory? categoryNamed(String name) {
    final key = name.trim().toLowerCase();
    return _expenseCategories
        .where((c) => c.name.toLowerCase() == key)
        .firstOrNull;
  }

  /// Form validator for the name field.
  String? validateName(String? value) =>
      (value ?? '').trim().isEmpty ? 'Give the budget a name' : null;

  /// What to tell the user when saving or deleting fails.
  static String messageFor(Object? error) => switch (error) {
    BudgetException(problem: BudgetProblem.emptyName) =>
      'Give the budget a name.',
    BudgetException(problem: BudgetProblem.duplicateName) =>
      'You already have a budget with that name.',
    BudgetException(problem: BudgetProblem.categoryTaken) =>
      'You already have a category with that name.',
    BudgetException(problem: BudgetProblem.inUse) =>
      "Money was spent on this budget this cycle, so it can't be deleted "
          'yet.',
    _ => "Couldn't save. Please try again.",
  };

  /// Form validator for the limit field.
  String? validateLimit(String? value) {
    final amount = parseAmount(value ?? '');
    if (amount == null) return 'Enter a monthly limit';
    if (amount <= 0) return 'The limit must be more than zero';
    return null;
  }

  void _onDataChanged() {
    if (!_disposed) load.execute();
  }

  Future<Result<void>> _load() async {
    final results = await (
      _budgetRepository.getBudgets(),
      _transactionRepository.getTransactions(),
      _categoryRepository.getCategories(type: TransactionType.expense),
    ).wait;
    switch (results) {
      case (
        Ok(value: final budgets),
        Ok(value: final transactions),
        Ok(value: final categories),
      ):
        final c = cycle;
        _progress = BudgetProgress.forPeriod(
          budgets,
          transactions,
          c.start,
          c.end,
          alertAt: _settingsRepository.budgetAlertPercent / 100,
        );
        _expenseCategories = categories;
        _transactions = transactions;
        _loaded = true;
        _notify();
        return const Result.ok(null);
      case (Error(:final error), _, _) ||
          (_, Error(:final error), _) ||
          (_, _, Error(:final error)):
        _notify();
        return Result.error(error);
    }
  }

  Future<Result<void>> _save(BudgetInput input) async {
    final limit = parseAmount(input.limit);
    if (limit == null || limit <= 0) {
      return Result.error(Exception('Invalid limit'));
    }
    final name = input.name.trim();
    if (name.isEmpty) {
      return const Result.error(BudgetException(BudgetProblem.emptyName));
    }
    final existing = input.budget;
    final clash = _progress.any(
      (p) =>
          p.budget.id != existing?.id &&
          p.budget.categoryName.toLowerCase() == name.toLowerCase(),
    );
    if (clash) {
      return const Result.error(BudgetException(BudgetProblem.duplicateName));
    }

    final filed = await _fileUnder(existing, name, input.icon);
    final TransactionCategory category;
    switch (filed) {
      case Ok(:final value):
        category = value;
      case Error(:final error):
        return Result.error(error);
    }

    // Carrying over counts from the cycle it was switched on in. A fixed
    // budget is paid in one go, so it never carries over.
    final rolloverFrom = input.rollover && !input.fixed
        ? existing?.rolloverFrom ?? cycle.start
        : null;
    final budget =
        existing?.copyWith(
          categoryName: category.name,
          categoryIcon: category.icon,
          categoryColor: category.color,
          limit: limit,
          rolloverFrom: rolloverFrom,
          clearRollover: rolloverFrom == null,
          fixed: input.fixed,
        ) ??
        Budget(
          id: '',
          categoryName: category.name,
          categoryIcon: category.icon,
          categoryColor: category.color,
          limit: limit,
          rolloverFrom: rolloverFrom,
          fixed: input.fixed,
        );
    final result = await _budgetRepository.saveBudget(budget);
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  /// The expense category the budget counts: the one it already follows
  /// (renamed or given a new icon when those changed), an existing one
  /// called [name], or a new one.
  Future<Result<TransactionCategory>> _fileUnder(
    Budget? existing,
    String name,
    String icon,
  ) async {
    final current = existing == null
        ? null
        : categoryNamed(existing.categoryName);
    final named = categoryNamed(name);
    if (current != null && named != null && named.id != current.id) {
      return const Result.error(BudgetException(BudgetProblem.categoryTaken));
    }
    final base = current ?? named;
    if (base == null) {
      return _categoryRepository.saveCategory(
        TransactionCategory(
          id: '',
          name: name,
          icon: icon,
          color: 0,
          type: TransactionType.expense,
        ),
      );
    }
    if (base.name == name && base.icon == icon) return Result.ok(base);
    final saved = await _categoryRepository.saveCategory(
      TransactionCategory(
        id: base.id,
        name: name,
        icon: icon,
        color: base.color,
        type: base.type,
      ),
    );
    return switch (saved) {
      Ok() => saved,
      Error(error: CategoryException(problem: CategoryProblem.duplicateName)) =>
        const Result.error(BudgetException(BudgetProblem.categoryTaken)),
      Error() => saved,
    };
  }

  Future<Result<void>> _delete(String id) async {
    final progress = progressOf(id);
    if (progress != null && !canDelete(progress)) {
      return const Result.error(BudgetException(BudgetProblem.inUse));
    }
    return _budgetRepository.deleteBudget(id);
  }

  Future<Result<void>> _reorder((int, int) move) async {
    final (from, target) = move;
    if (from < 0 || from >= _progress.length) {
      return Result.error(Exception('No budget at index $from'));
    }
    final to = target.clamp(0, _progress.length - 1);
    if (to == from) return const Result.ok(null);
    final reordered = [..._progress];
    reordered.insert(to, reordered.removeAt(from));
    _progress = reordered;
    _notify();
    return _budgetRepository.reorderBudgets([
      for (final p in reordered) p.budget.id,
    ]);
  }

  Future<Result<void>> _markPaid(BudgetProgress progress) async {
    final budget = progress.budget;
    final amount = progress.toPay;
    if (!progress.isFixed || amount <= 0) {
      return Result.error(Exception('Nothing to pay on ${budget.id}'));
    }
    final category =
        categoryNamed(budget.categoryName) ??
        TransactionCategory(
          id: '',
          name: budget.categoryName,
          icon: budget.categoryIcon,
          color: budget.categoryColor,
          type: TransactionType.expense,
        );
    final added = await _transactionRepository.addTransaction(
      TransactionDraft(
        title: budget.categoryName,
        amount: amount,
        category: category,
        date: _clock(),
        walletId:
            _settingsRepository.defaultWalletId ?? Transaction.defaultWalletId,
      ),
    );
    return switch (added) {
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
    _budgetRepository.removeListener(_onDataChanged);
    _transactionRepository.removeListener(_onDataChanged);
    _settingsRepository.removeListener(_onDataChanged);
    load.dispose();
    save.dispose();
    delete.dispose();
    reorder.dispose();
    markPaid.dispose();
    super.dispose();
  }
}
