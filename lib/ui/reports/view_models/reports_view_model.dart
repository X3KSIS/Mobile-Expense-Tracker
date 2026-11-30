import 'package:flutter/foundation.dart';

import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../data/repositories/bill/bill_repository.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/bill_match.dart';
import '../../../domain/models/recurring_payment.dart';
import '../../../domain/models/spending_insight.dart';
import '../../../domain/models/transaction.dart';
import '../../../utils/command.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';

/// Spending in one category for the selected month.
class CategorySpend {
  const CategorySpend({
    required this.name,
    required this.icon,
    required this.color,
    required this.amount,
    required this.share,
  });

  final String name;
  final String icon;
  final int color;
  final double amount;

  /// Fraction of the month's expenses, 0–1.
  final double share;
}

/// Income and expenses for one month.
class MonthTotals {
  const MonthTotals({
    required this.month,
    required this.income,
    required this.expenses,
  });

  /// First day of the month.
  final DateTime month;
  final double income;
  final double expenses;

  double get net => income - expenses;
}

/// Spending on one day, for the heatmap.
class DaySpend {
  const DaySpend({required this.day, required this.amount});

  final DateTime day;
  final double amount;
}

/// State for the Reports tab. Everything is scoped to [month], which the
/// month switcher and the trend chart change. Reloads when transactions
/// change.
class ReportsViewModel extends ChangeNotifier {
  ReportsViewModel({
    required this._transactionRepository,
    this._billRepository,
    DateTime Function()? clock,
    this.trendLength = 6,
  }) : _clock = clock ?? DateTime.now {
    _month = monthOf(_clock());
    _transactionRepository.addListener(_onTransactionsChanged);
    _billRepository?.addListener(_onTransactionsChanged);
    load = Command0<void>(_load)..execute();
  }

  final TransactionRepository _transactionRepository;

  /// The user's bills, counted with the regular payments; none without.
  final BillRepository? _billRepository;
  List<Bill> _bills = const [];
  final DateTime Function() _clock;

  /// Months shown in the trend chart, ending with the current month.
  final int trendLength;

  late final Command0<void> load;

  List<Transaction> _all = const [];
  late DateTime _month;
  DateTime? _selectedDay;
  bool _loaded = false;
  bool _disposed = false;

  /// First day of the month being reported on.
  DateTime get month => _month;

  DateTime get currentMonth => monthOf(_clock());

  /// True while the selected month is still running, so comparisons are
  /// "so far" against the same point last month.
  bool get isCurrentMonth => _month == currentMonth;

  /// Today, for due dates.
  DateTime get now => _clock();

  /// Repeat payments found in the spending as of today (not tied to the
  /// selected month), largest monthly cost first, without those the
  /// user's [bills] already stand for.
  List<RecurringPayment> get recurring {
    _checkDay();
    return _recurring ??= BillMatch.withoutBills(
      RecurringPayments.detect(_all, _clock()),
      _bills,
    );
  }

  // Detecting regular payments and habits goes through every transaction,
  // so the results are kept until the data, the month or the day changes
  // instead of being worked out on every rebuild.
  List<RecurringPayment>? _recurring;
  List<SpendingInsight>? _insights;
  DateTime? _derivedOn;

  /// Forgets the kept results when the day has changed since they were
  /// worked out (due dates and "so far" move with it).
  void _checkDay() {
    final today = dateOnly(_clock());
    if (_derivedOn != today) {
      _recurring = null;
      _insights = null;
      _derivedOn = today;
    }
  }

  /// The bills the user set up.
  List<Bill> get bills => _bills;

  /// What [bills] cost in an average month.
  double get billsMonthlyTotal => BillMatch.monthlyTotal(_bills);

  /// What [recurring] and [bills] cost in an average month.
  double get recurringMonthlyTotal =>
      RecurringPayments.monthlyTotal(recurring) + billsMonthlyTotal;

  /// Spending habits for the selected month, most worth acting on first.
  List<SpendingInsight> get insights {
    _checkDay();
    return _insights ??= SpendingInsights.compute(
      transactions: _all,
      month: _month,
      now: _clock(),
    );
  }

  DateTime get previousMonth => DateTime(_month.year, _month.month - 1);

  bool get canGoForward => _month.isBefore(currentMonth);

  bool get canGoBack => _month.isAfter(earliestMonth);

  /// The first month with a transaction (this month when there are none):
  /// how far back the month picker goes.
  DateTime get earliestMonth {
    if (_all.isEmpty) return currentMonth;
    final first = _all
        .map((t) => t.date)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final month = monthOf(first);
    return month.isAfter(currentMonth) ? currentMonth : month;
  }

  /// What was spent in [month], for the month picker.
  double spentIn(DateTime month) =>
      _inMonth(monthOf(month))
          .where((t) => !t.isIncome)
          .fold(0, (sum, t) => sum + t.amount);

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  MonthTotals get totals => _totalsFor(_month);

  MonthTotals get previousTotals => _totalsFor(previousMonth);

  /// The selected month's expenses by category, largest first.
  List<CategorySpend> get categories {
    final byName = <String, Transaction>{};
    final amounts = <String, double>{};
    for (final t in _inMonth(_month).where((t) => !t.isIncome)) {
      byName.putIfAbsent(t.categoryName, () => t);
      amounts.update(
        t.categoryName,
        (a) => a + t.amount,
        ifAbsent: () => t.amount,
      );
    }
    final total = amounts.values.fold(0.0, (a, b) => a + b);
    final list = [
      for (final entry in amounts.entries)
        CategorySpend(
          name: entry.key,
          icon: byName[entry.key]!.categoryIcon,
          color: byName[entry.key]!.categoryColor,
          amount: entry.value,
          share: total == 0 ? 0 : entry.value / total,
        ),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    return list;
  }

  /// [trendLength] months, oldest first: the latest ones, or the ones
  /// ending at the selected month when it is older than those.
  List<MonthTotals> get trend {
    final windowStart = DateTime(
      currentMonth.year,
      currentMonth.month - trendLength + 1,
    );
    final end = _month.isBefore(windowStart) ? _month : currentMonth;
    return [
      for (var i = trendLength - 1; i >= 0; i--)
        _totalsFor(DateTime(end.year, end.month - i)),
    ];
  }

  /// Spending for every day of the selected month, in order.
  List<DaySpend> get days {
    final lastDay = DateTime(_month.year, _month.month + 1, 0).day;
    final totals = List<double>.filled(lastDay, 0);
    for (final t in _inMonth(_month).where((t) => !t.isIncome)) {
      totals[t.date.day - 1] += t.amount;
    }
    return [
      for (var d = 1; d <= lastDay; d++)
        DaySpend(
          day: DateTime(_month.year, _month.month, d),
          amount: totals[d - 1],
        ),
    ];
  }

  /// The heatmap day the user tapped, or null.
  DaySpend? get selectedDay {
    final day = _selectedDay;
    if (day == null) return null;
    return days.firstWhere((d) => d.day == day);
  }

  /// Days after today in the current month have not happened yet.
  bool isFuture(DateTime day) => day.isAfter(dateOnly(_clock()));

  void goBack() {
    if (canGoBack) _setMonth(previousMonth);
  }

  void goForward() {
    if (canGoForward) _setMonth(DateTime(_month.year, _month.month + 1));
  }

  void selectMonth(DateTime month) => _setMonth(monthOf(month));

  void selectDay(DateTime day) {
    _selectedDay = _selectedDay == day ? null : day;
    _notify();
  }

  void _setMonth(DateTime month) {
    if (month == _month) return;
    _month = month;
    _selectedDay = null;
    _insights = null;
    _notify();
  }

  Iterable<Transaction> _inMonth(DateTime month) =>
      _all.where((t) => t.isInMonth(month));

  MonthTotals _totalsFor(DateTime month) {
    var income = 0.0;
    var expenses = 0.0;
    for (final t in _inMonth(month)) {
      if (t.isIncome) {
        income += t.amount;
      } else {
        expenses += t.amount;
      }
    }
    return MonthTotals(month: month, income: income, expenses: expenses);
  }

  void _onTransactionsChanged() {
    if (!_disposed) load.execute();
  }

  Future<Result<void>> _load() async {
    final (result, bills) = await (
      _transactionRepository.getTransactions(),
      _billRepository?.getBills() ?? Future.value(const Result.ok(<Bill>[])),
    ).wait;
    if (bills case Ok(:final value)) _bills = value;
    switch (result) {
      case Ok(:final value):
        _all = value;
        _loaded = true;
        _recurring = null;
        _insights = null;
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
    _transactionRepository.removeListener(_onTransactionsChanged);
    _billRepository?.removeListener(_onTransactionsChanged);
    load.dispose();
    super.dispose();
  }
}
