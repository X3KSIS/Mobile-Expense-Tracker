import 'bill.dart';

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

  /// The bill paid by an expense titled [title] on [date], or null.
  static Bill? find({
    required String title,
    required DateTime date,
    required List<Bill> bills,
  }) {
    // Joined, so "DS TV" still finds "dstv".
    final squashed = title.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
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
