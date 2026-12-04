import 'budget.dart';
import 'budget_alert.dart';
import 'transaction.dart';

/// Where a budget stands this month.
enum BudgetStatus {
  /// Nothing spent yet.
  notStarted,

  /// Spending is below the warning level.
  onTrack,

  /// At or above the alert threshold, but not over the limit.
  nearLimit,

  /// Spent more than the limit.
  overLimit,
}

/// Where a fixed budget (rent, a subscription) stands this cycle.
enum PaymentStatus {
  /// Nothing paid yet.
  notPaid,

  /// Some of it paid, some still to pay.
  partlyPaid,

  /// Paid in full.
  paid,
}

/// How much of a [Budget] has been spent in one pay cycle (or month).
class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    required this.spent,
    this.carried = 0,
    this.alertAt = defaultAlertAt,
  });

  /// How many earlier cycles a carry-over looks back at most.
  static const int maxCarryCycles = 24;

  /// The warning level when the user has not chosen one: 80%.
  static const double defaultAlertAt = 0.8;

  /// Budgets at or above this fraction of their limit raise an alert.
  final double alertAt;

  final Budget budget;

  /// Expenses in the budget's category this period, positive.
  final double spent;

  /// Carried over from earlier cycles when the budget rolls over: positive
  /// when money was left, negative when it went over. Zero otherwise.
  final double carried;

  /// The limit for this period: the budget's limit plus what was carried
  /// over, never below zero.
  double get limit {
    final total = budget.limit + carried;
    return total < 0 ? 0 : total;
  }

  /// Fraction of the limit spent: 0.97 means 97 %. Can exceed 1. Spending
  /// against a limit used up by an earlier overspend counts as over.
  double get percentUsed {
    if (limit > 0) return spent / limit;
    return spent > 0 ? 1 + spent / budget.limit : 0;
  }

  /// [percentUsed] as a whole percentage, e.g. 97.
  int get percentRounded => (percentUsed * 100).round();

  /// Amount left before the limit, never negative.
  double get remaining => spent >= limit ? 0 : limit - spent;

  /// Amount over the limit, never negative.
  double get overBy => spent > limit ? spent - limit : 0;

  /// A fixed budget counts as paid once what is still owed is within this
  /// share of its limit, so a subscription charged a few kwacha under
  /// (exchange rates move) still reads as paid.
  static const double paidTolerance = 0.05;

  /// Paid in one go (rent, a subscription) rather than spent day by day.
  bool get isFixed => budget.fixed;

  /// Whether spending went past the limit. Never for a fixed budget: paying
  /// a bill that cost a little more is not overspending.
  bool get isOverLimit => !isFixed && spent > limit;

  /// Whether to warn about this budget. Never for a fixed budget: paying it
  /// uses all of it by design.
  bool get needsAttention => !isFixed && percentUsed >= alertAt;

  /// Whether a fixed budget is paid this cycle.
  PaymentStatus get paymentStatus {
    if (spent <= 0) return PaymentStatus.notPaid;
    if (remaining <= limit * paidTolerance) return PaymentStatus.paid;
    return PaymentStatus.partlyPaid;
  }

  /// What is still to pay on a fixed budget this cycle; zero once it is
  /// paid, and always zero for a budget spent day by day.
  double get toPay =>
      isFixed && paymentStatus != PaymentStatus.paid ? remaining : 0;

  BudgetStatus get status {
    if (isOverLimit) return BudgetStatus.overLimit;
    if (needsAttention) return BudgetStatus.nearLimit;
    if (spent <= 0) return BudgetStatus.notStarted;
    return BudgetStatus.onTrack;
  }

  BudgetAlert toAlert() => BudgetAlert(
    categoryName: budget.categoryName,
    percentUsed: percentUsed,
    remaining: remaining,
  );

  /// Progress for each budget from the expenses in [month].
  static List<BudgetProgress> forMonth(
    List<Budget> budgets,
    List<Transaction> transactions,
    DateTime month, {
    double alertAt = defaultAlertAt,
  }) => forPeriod(
    budgets,
    transactions,
    DateTime(month.year, month.month),
    DateTime(month.year, month.month + 1),
    alertAt: alertAt,
  );

  /// Progress for each budget from the expenses on or after [start] and
  /// before [end], e.g. one pay cycle.
  static List<BudgetProgress> forPeriod(
    List<Budget> budgets,
    List<Transaction> transactions,
    DateTime start,
    DateTime end, {
    double alertAt = defaultAlertAt,
  }) {
    final spentByCategory = <String, double>{};
    for (final t in transactions) {
      if (t.isIncome || !t.isBetween(start, end)) continue;
      spentByCategory.update(
        t.categoryName,
        (total) => total + t.amount,
        ifAbsent: () => t.amount,
      );
    }
    return [
      for (final budget in budgets)
        BudgetProgress(
          budget: budget,
          spent: spentByCategory[budget.categoryName] ?? 0,
          carried: carriedInto(budget, transactions, start),
          alertAt: alertAt,
        ),
    ];
  }

  /// What [budget] carries into the period starting at [start]: zero when
  /// it doesn't roll over. Walks the monthly cycles before [start] from
  /// the one in which carrying over was switched on (at most
  /// [maxCarryCycles]), each starting with its limit plus the carry before
  /// it. Uses the budget's current limit for every cycle.
  static double carriedInto(
    Budget budget,
    List<Transaction> transactions,
    DateTime start,
  ) {
    final from = budget.rolloverFrom;
    if (from == null) return 0;
    final starts = <DateTime>[];
    for (var k = 1; k <= maxCarryCycles; k++) {
      final s = DateTime(start.year, start.month - k, start.day);
      if (s.isBefore(DateTime(from.year, from.month, from.day))) break;
      starts.add(s);
    }
    if (starts.isEmpty) return 0;
    final cycles = starts.reversed.toList();
    final spent = List<double>.filled(cycles.length, 0);
    for (final t in transactions) {
      if (t.isIncome || t.categoryName != budget.categoryName) continue;
      if (t.date.isBefore(cycles.first) || !t.date.isBefore(start)) continue;
      var i = cycles.length - 1;
      while (i > 0 && t.date.isBefore(cycles[i])) {
        i--;
      }
      spent[i] += t.amount;
    }
    var carry = 0.0;
    for (final amount in spent) {
      carry = budget.limit + carry - amount;
    }
    return carry;
  }

  /// The budget furthest towards (or over) its limit, or null when none has
  /// reached its warning level.
  static BudgetProgress? topAlert(List<BudgetProgress> progress) {
    BudgetProgress? top;
    for (final p in progress) {
      if (!p.needsAttention) continue;
      if (top == null || p.percentUsed > top.percentUsed) top = p;
    }
    return top;
  }

  @override
  bool operator ==(Object other) =>
      other is BudgetProgress &&
      other.budget == budget &&
      other.spent == spent &&
      other.carried == carried;

  @override
  int get hashCode => Object.hash(budget, spent, carried);

  @override
  String toString() => 'BudgetProgress(${budget.categoryName}, $spent)';
}
