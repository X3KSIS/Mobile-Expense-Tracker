import 'bill.dart';
import 'recurring_payment.dart';

/// Finds the bill an expense pays, so recording the payment can move the
/// bill to its next date instead of it being recorded twice.
///
/// A bill matches when it is overdue or due within [Bill.dueSoonDays]
/// days of the expense, and a word of its name (3 letters or more, not a
/// filler word like "bill") is in the expense's title: "DStv Compact"
/// matches "DSTV", "ZESCO prepaid" matches "Zesco units". With several
/// matches, the one sharing the most words wins, then the soonest due.
abstract final class BillMatch {
  /// Words too common in bill names to tell bills apart.
  static const Set<String> _filler = {
    'bill',
    'bills',
    'payment',
    'payments',
    'monthly',
    'weekly',
    'yearly',
    'the',
    'and',
    'for',
    'fee',
    'fees',
  };

  /// The significant words of [text], lowercase.
  static Set<String> words(String text) => {
    for (final word in text.toLowerCase().split(RegExp('[^a-z0-9]+')))
      if (word.length >= 3 && !_filler.contains(word)) word,
  };

  /// Joined lowercase letters and digits, so "DS TV" reads as "dstv".
  static String _squash(String text) =>
      text.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  /// Whether one of [bills] already stands for payments titled [title]
  /// (same name, or a significant word of a bill's name in it), whatever
  /// its due date. A regular payment found in the spending then shows as
  /// the bill, not twice.
  static bool covers(List<Bill> bills, String title) {
    final name = title.trim().toLowerCase();
    final squashed = _squash(title);
    return bills.any(
      (b) =>
          b.name.trim().toLowerCase() == name ||
          (squashed.length >= 3 && words(b.name).any(squashed.contains)),
    );
  }

  /// [payments] without those [bills] already stand for.
  static List<RecurringPayment> withoutBills(
    Iterable<RecurringPayment> payments,
    List<Bill> bills,
  ) => [
    for (final p in payments)
      if (!covers(bills, p.title)) p,
  ];

  /// What [bills] cost in an average month.
  static double monthlyTotal(Iterable<Bill> bills) =>
      bills.fold(0, (sum, b) => sum + b.monthlyCost);

  /// The bill paid by an expense titled [title] on [date], or null.
  static Bill? find({
    required String title,
    required DateTime date,
    required List<Bill> bills,
  }) {
    final squashed = _squash(title);
    if (squashed.length < 3) return null;
    final day = DateTime(date.year, date.month, date.day);
    final latestDue = DateTime(day.year, day.month, day.day + Bill.dueSoonDays);
    Bill? best;
    var bestScore = 0;
    for (final bill in bills) {
      if (bill.nextDue.isAfter(latestDue)) continue;
      final score = words(bill.name).where((w) => squashed.contains(w)).length;
      if (score == 0) continue;
      final better =
          score > bestScore ||
          (score == bestScore && bill.nextDue.isBefore(best!.nextDue));
      if (better) {
        best = bill;
        bestScore = score;
      }
    }
    return best;
  }
}
