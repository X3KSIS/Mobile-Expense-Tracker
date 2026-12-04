import 'bill.dart';
import 'bill_match.dart';
import 'budget.dart';
import 'budget_progress.dart';
import 'pay_cycle.dart';
import 'transaction.dart';

/// Costs paid in one go (rent, Netflix, Spotify) rather than day by day:
/// fixed budgets and bills. They are paid or not paid, so they are kept
/// aside from what is safe to spend instead of being spread per day.
abstract final class FixedCosts {
  /// The most times one bill is counted before payday (a weekly bill in a
  /// long cycle), so a bad date can't loop for ever.
  static const int _maxDueTimes = 10;

  /// Category names of the [budgets] marked fixed, lowercase.
  static Set<String> categories(Iterable<Budget> budgets) => {
    for (final b in budgets)
      if (b.fixed) b.categoryName.toLowerCase(),
  };

  /// What fixed costs still need before the end of [cycle]: what is left
  /// to pay on each fixed budget this cycle, plus every time a bill falls
  /// due before payday (overdue ones included). A bill filed under a fixed
  /// budget's category is that budget, so it isn't counted twice.
  static double toPay({
    required PayCycle cycle,
    required List<Budget> budgets,
    required List<Transaction> transactions,
    List<Bill> bills = const [],
  }) {
    final fixed = [
      for (final b in budgets)
        if (b.fixed) b,
    ];
    var total = BudgetProgress.forPeriod(
      fixed,
      transactions,
      cycle.start,
      cycle.end,
    ).fold<double>(0, (sum, p) => sum + p.toPay);
    final covered = categories(fixed);
    for (final bill in bills) {
      if (covered.contains(bill.categoryName.toLowerCase())) continue;
      var due = bill.nextDue;
      for (var i = 0; i < _maxDueTimes && due.isBefore(cycle.end); i++) {
        total += bill.amount;
        due = bill.cadence.next(due, bill.anchorDay);
      }
    }
    return total;
  }

  /// Whether [t] pays a fixed cost: it is filed under a fixed budget's
  /// category, or a significant word of a bill's name is in its title
  /// ("DStv Compact" for a "DSTV" bill).
  static bool isPayment(
    Transaction t, {
    required Set<String> fixedCategories,
    List<Bill> bills = const [],
  }) {
    if (t.isIncome) return false;
    if (fixedCategories.contains(t.categoryName.toLowerCase())) return true;
    final words = BillMatch.words(t.title);
    return bills.any((b) => BillMatch.words(b.name).any(words.contains));
  }
}
