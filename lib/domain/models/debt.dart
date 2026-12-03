/// Which way the money goes.
enum DebtDirection {
  /// The user borrowed and pays it back.
  iOwe,

  /// The user lent it and is paid back.
  owedToMe,
}

/// Money the user owes someone, or someone owes the user: a loan from a
/// friend, a chilimba payout, a salary advance, money lent to a relative.
class Debt {
  const Debt({
    required this.id,
    required this.person,
    required this.direction,
    required this.amount,
    required this.startedAt,
    this.dueDate,
    this.note,
    this.closedAt,
  });

  final String id;

  /// Who the money is owed to or by, e.g. "Mum" or "Bank advance".
  final String person;
  final DebtDirection direction;

  /// The whole amount borrowed or lent, positive.
  final double amount;

  /// When the money was borrowed or lent.
  final DateTime startedAt;

  /// When it should be paid back by, if agreed.
  final DateTime? dueDate;
  final String? note;

  /// When the user marked it settled before it was paid in full (written
  /// off or forgiven). Null while it runs.
  final DateTime? closedAt;

  bool get iOwe => direction == DebtDirection.iOwe;

  Debt copyWith({
    String? id,
    String? person,
    DebtDirection? direction,
    double? amount,
    DateTime? startedAt,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? note,
    bool clearNote = false,
    DateTime? closedAt,
    bool reopen = false,
  }) => Debt(
    id: id ?? this.id,
    person: person ?? this.person,
    direction: direction ?? this.direction,
    amount: amount ?? this.amount,
    startedAt: startedAt ?? this.startedAt,
    dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
    note: clearNote ? null : note ?? this.note,
    closedAt: reopen ? null : closedAt ?? this.closedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Debt &&
      other.id == id &&
      other.person == person &&
      other.direction == direction &&
      other.amount == amount &&
      other.startedAt == startedAt &&
      other.dueDate == dueDate &&
      other.note == note &&
      other.closedAt == closedAt;

  @override
  int get hashCode => Object.hash(
    id,
    person,
    direction,
    amount,
    startedAt,
    dueDate,
    note,
    closedAt,
  );

  @override
  String toString() => 'Debt($person, ${direction.name}, $amount)';
}

/// A repayment towards a [Debt]: paid by the user, or received.
class DebtPayment {
  const DebtPayment({
    required this.id,
    required this.debtId,
    required this.amount,
    required this.date,
    this.note,
  });

  final String id;
  final String debtId;

  /// Positive.
  final double amount;
  final DateTime date;
  final String? note;

  @override
  bool operator ==(Object other) =>
      other is DebtPayment &&
      other.id == id &&
      other.debtId == debtId &&
      other.amount == amount &&
      other.date == date &&
      other.note == note;

  @override
  int get hashCode => Object.hash(id, debtId, amount, date, note);

  @override
  String toString() => 'DebtPayment($debtId, $amount)';
}

/// A debt with its repayments: what is paid, what is left, and whether
/// it is overdue.
class DebtStanding {
  const DebtStanding({required this.debt, required this.payments});

  /// Builds one for each debt from all [payments], newest payment first.
  static List<DebtStanding> of(List<Debt> debts, List<DebtPayment> payments) {
    final byDebt = <String, List<DebtPayment>>{};
    for (final p in payments) {
      (byDebt[p.debtId] ??= []).add(p);
    }
    return [
      for (final d in debts)
        DebtStanding(
          debt: d,
          payments: [...?byDebt[d.id]]
            ..sort((a, b) => b.date.compareTo(a.date)),
        ),
    ];
  }

  final Debt debt;

  /// Newest first.
  final List<DebtPayment> payments;

  /// Paid back so far.
  double get paid => payments.fold(0, (sum, p) => sum + p.amount);

  /// Still to pay, never below zero.
  double get remaining {
    final left = debt.amount - paid;
    return left > 0 ? left : 0;
  }

  /// Paid beyond the amount (e.g. with interest), else 0.
  double get overpaid {
    final over = paid - debt.amount;
    return over > 0 ? over : 0;
  }

  /// How much is paid back, from 0 to 1.
  double get progress {
    if (debt.amount <= 0) return 1;
    final p = paid / debt.amount;
    return p > 1 ? 1 : p;
  }

  /// Paid in full, or marked settled.
  bool get isSettled => remaining <= 0 || debt.closedAt != null;

  /// Paid in full (not just marked settled).
  bool get isPaidOff => remaining <= 0;

  /// When it was settled: the closing date, or the last payment.
  DateTime? get settledAt =>
      debt.closedAt ?? (isPaidOff ? payments.firstOrNull?.date : null);

  /// Past its due date with money still to pay.
  bool isOverdueOn(DateTime now) {
    final due = debt.dueDate;
    if (due == null || isSettled) return false;
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(due.year, due.month, due.day).isBefore(today);
  }

  /// Days until it is due (0 today, negative when overdue), or null.
  int? daysUntilDue(DateTime now) {
    final due = debt.dueDate;
    if (due == null) return null;
    final today = DateTime.utc(now.year, now.month, now.day);
    return DateTime.utc(due.year, due.month, due.day).difference(today).inDays;
  }
}
