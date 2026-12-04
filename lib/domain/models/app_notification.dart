import 'bill.dart';
import 'bill_match.dart';
import 'budget.dart';
import 'budget_progress.dart';
import 'detected_payment.dart';
import 'recurring_payment.dart';
import 'transaction.dart';

/// What a notification is about.
enum NotificationKind {
  /// A budget went over its limit this pay cycle.
  overBudget,

  /// A budget reached the warning level this pay cycle.
  nearBudget,

  /// A regular payment's usual date has passed without it.
  paymentLate,

  /// A regular payment is due within a few days.
  paymentDueSoon,

  /// Payments read from messages are waiting to be added.
  paymentsToReview,

  /// A bill's due date passed without it being marked paid.
  billOverdue,

  /// A bill is due within 3 days.
  billDue,
}

/// Something about the user's spending worth a look, worked out from
/// their data (nothing is stored but when they last looked).
///
/// [at] is when it became true, e.g. the expense that took a budget over
/// its limit, so the app can tell what is new since the user last looked.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.subject,
    required this.at,
    this.amount = 0,
    this.percent = 0,
    this.count = 0,
    this.due,
  });

  /// Stable for the same event, e.g. `over:<budget id>:<cycle start>`.
  final String id;
  final NotificationKind kind;

  /// The budget's category, the regular payment's title or the bill's
  /// name.
  final String subject;
  final DateTime at;

  /// Over the limit by, or the usual payment amount.
  final double amount;

  /// How much of the budget is used, e.g. 85.
  final int percent;

  /// How many payments wait to be reviewed.
  final int count;

  /// A regular payment's due date.
  final DateTime? due;

  bool isNewSince(DateTime? seenAt) => seenAt == null || at.isAfter(seenAt);

  @override
  bool operator ==(Object other) =>
      other is AppNotification &&
      other.id == id &&
      other.at == at &&
      other.amount == amount &&
      other.percent == percent &&
      other.count == count;

  @override
  int get hashCode => Object.hash(id, at, amount, percent, count);
}

/// Works out the notifications from budgets, expenses, regular payments
/// and payments waiting for review.
abstract final class SpendingNotifications {
  /// Newest first.
  ///
  /// Budgets are measured over the pay cycle from [cycleStart] (inclusive)
  /// to [cycleEnd] (exclusive), warning at [alertAt] of the limit. Budget
  /// notifications are left out when [budgetAlerts] is false.
  static List<AppNotification> compute({
    required List<Budget> budgets,
    required List<Transaction> transactions,
    required DateTime cycleStart,
    required DateTime cycleEnd,
    required double alertAt,
    required List<DetectedPayment> toReview,
    required DateTime now,
    bool budgetAlerts = true,
    List<Bill> bills = const [],
  }) {
    // A regular payment the user tracks as a bill shows as the bill.
    final found = <AppNotification>[
      if (budgetAlerts)
        ..._budgets(budgets, transactions, cycleStart, cycleEnd, alertAt),
      ..._payments(
        BillMatch.withoutBills(
          RecurringPayments.detect(transactions, now),
          bills,
        ),
      ),
      ..._bills(bills, now),
      ?_review(toReview),
    ];
    // Nothing from the future, e.g. a payment due later than "soon".
    found.removeWhere((n) => n.at.isAfter(now));
    found.sort((a, b) => b.at.compareTo(a.at));
    return found;
  }

  static Iterable<AppNotification> _budgets(
    List<Budget> budgets,
    List<Transaction> transactions,
    DateTime start,
    DateTime end,
    double alertAt,
  ) sync* {
    final key = _day(start);
    for (final budget in budgets) {
      // Paying a fixed cost (rent, a subscription) uses all of it by design.
      if (budget.limit <= 0 || budget.fixed) continue;
      // Includes what a rolling-over budget carried in.
      final carried = BudgetProgress.carriedInto(budget, transactions, start);
      final limit = budget.limit + carried;
      final spending =
          transactions
              .where(
                (t) =>
                    t.type == TransactionType.expense &&
                    t.categoryName == budget.categoryName &&
                    !t.date.isBefore(start) &&
                    t.date.isBefore(end),
              )
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      var spent = 0.0;
      DateTime? reachedWarning;
      DateTime? wentOver;
      for (final t in spending) {
        spent += t.amount;
        if (reachedWarning == null && spent >= limit * alertAt) {
          reachedWarning = t.date;
        }
        if (wentOver == null && spent > limit) wentOver = t.date;
      }
      final percent = limit > 0
          ? (spent / limit * 100).round()
          : (100 + spent / budget.limit * 100).round();
      if (wentOver != null) {
        yield AppNotification(
          id: 'over:${budget.id}:$key',
          kind: NotificationKind.overBudget,
          subject: budget.categoryName,
          at: wentOver,
          amount: spent - (limit < 0 ? 0 : limit),
          percent: percent,
        );
      } else if (reachedWarning != null) {
        yield AppNotification(
          id: 'near:${budget.id}:$key',
          kind: NotificationKind.nearBudget,
          subject: budget.categoryName,
          at: reachedWarning,
          percent: percent,
        );
      }
    }
  }

  static Iterable<AppNotification> _bills(
    List<Bill> bills,
    DateTime now,
  ) sync* {
    for (final b in bills) {
      final days = b.daysUntil(now);
      final due = b.nextDue;
      final key = '${b.id}:${_day(due)}';
      if (days < 0) {
        yield AppNotification(
          id: 'bill-late:$key',
          kind: NotificationKind.billOverdue,
          subject: b.name,
          at: DateTime(due.year, due.month, due.day + 1),
          amount: b.amount,
          due: due,
        );
      } else if (days <= 3) {
        yield AppNotification(
          id: 'bill-due:$key',
          kind: NotificationKind.billDue,
          subject: b.name,
          at: DateTime(due.year, due.month, due.day - 3),
          amount: b.amount,
          due: due,
        );
      }
    }
  }

  static Iterable<AppNotification> _payments(
    Iterable<RecurringPayment> payments,
  ) sync* {
    for (final p in payments) {
      final due = p.nextDue;
      final key = '${p.title.toLowerCase()}:${_day(due)}';
      switch (p.status) {
        case RecurringStatus.late:
          yield AppNotification(
            id: 'late:$key',
            kind: NotificationKind.paymentLate,
            subject: p.title,
            at: due.add(const Duration(days: 1)),
            amount: p.amount,
            due: due,
          );
        case RecurringStatus.dueSoon:
          yield AppNotification(
            id: 'due:$key',
            kind: NotificationKind.paymentDueSoon,
            subject: p.title,
            at: due.subtract(
              const Duration(days: RecurringPayments.dueSoonDays),
            ),
            amount: p.amount,
            due: due,
          );
        case RecurringStatus.upcoming:
          break;
      }
    }
  }

  static AppNotification? _review(List<DetectedPayment> pending) {
    if (pending.isEmpty) return null;
    final latest = pending
        .map((p) => p.receivedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return AppNotification(
      id: 'review',
      kind: NotificationKind.paymentsToReview,
      subject: '',
      at: latest,
      count: pending.length,
    );
  }

  static String _day(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';
}
