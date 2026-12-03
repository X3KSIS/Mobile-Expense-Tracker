import 'package:flutter_expensetracker/domain/models/debt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 3, 10);

  Debt debt({DateTime? due, DateTime? closedAt, double amount = 1000}) => Debt(
    id: 'd1',
    person: 'Chanda',
    direction: DebtDirection.iOwe,
    amount: amount,
    startedAt: DateTime(2026, 11, 1),
    dueDate: due,
    closedAt: closedAt,
  );

  DebtPayment pay(double amount, int day) => DebtPayment(
    id: 'p$day',
    debtId: 'd1',
    amount: amount,
    date: DateTime(2026, 11, day),
  );

  DebtStanding standing(Debt d, List<DebtPayment> payments) =>
      DebtStanding.of([d], payments).single;

  test('adds up what is paid and what is left, newest payment first', () {
    final s = standing(debt(), [pay(200, 5), pay(300, 20)]);

    expect(s.paid, 500);
    expect(s.remaining, 500);
    expect(s.progress, 0.5);
    expect(s.payments.first.id, 'p20');
    expect(s.isSettled, isFalse);
  });

  test('ignores payments of other debts', () {
    final other = DebtPayment(
      id: 'x',
      debtId: 'd2',
      amount: 900,
      date: DateTime(2026, 11, 2),
    );
    expect(standing(debt(), [other]).paid, 0);
  });

  test('paid in full is settled, and paying more shows as over', () {
    final s = standing(debt(), [pay(700, 5), pay(400, 20)]);

    expect(s.remaining, 0);
    expect(s.overpaid, 100);
    expect(s.progress, 1);
    expect(s.isPaidOff, isTrue);
    expect(s.settledAt, DateTime(2026, 11, 20));
  });

  test('marked settled with money left', () {
    final closed = DateTime(2026, 11, 30);
    final s = standing(debt(closedAt: closed), [pay(200, 5)]);

    expect(s.isSettled, isTrue);
    expect(s.isPaidOff, isFalse);
    expect(s.remaining, 800);
    expect(s.settledAt, closed);
  });

  test('overdue only after the due day, and never once settled', () {
    expect(
      standing(debt(due: DateTime(2026, 12, 3)), []).isOverdueOn(now),
      isFalse,
    );
    expect(
      standing(debt(due: DateTime(2026, 12, 2)), []).isOverdueOn(now),
      isTrue,
    );
    expect(
      standing(debt(due: DateTime(2026, 12, 2)), [
        pay(1000, 5),
      ]).isOverdueOn(now),
      isFalse,
    );
    expect(
      standing(debt(due: DateTime(2026, 12, 10)), []).daysUntilDue(now),
      7,
    );
    expect(standing(debt(), []).daysUntilDue(now), isNull);
  });

  test('copyWith clears and reopens', () {
    final d = debt(due: DateTime(2026, 12, 10), closedAt: now);
    expect(d.copyWith(clearDueDate: true).dueDate, isNull);
    expect(d.copyWith(reopen: true).closedAt, isNull);
    expect(d.copyWith(person: 'Mum').dueDate, d.dueDate);
  });
}
