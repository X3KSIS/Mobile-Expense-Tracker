import 'package:flutter_expensetracker/domain/models/budget.dart';
import 'package:flutter_expensetracker/domain/models/budget_progress.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Payday 25: the cycle containing 3 December runs 25 Nov to 25 Dec.
  final start = DateTime(2026, 11, 25);
  final end = DateTime(2026, 12, 25);

  Budget budget({DateTime? rolloverFrom, double limit = 1000}) => Budget(
    id: 'b1',
    categoryName: 'Groceries',
    categoryIcon: 'groceries',
    categoryColor: 0,
    limit: limit,
    rolloverFrom: rolloverFrom,
  );

  var n = 0;
  Transaction spend(double amount, DateTime date, {String? category}) =>
      Transaction(
        id: 't${n++}',
        title: 'Shop',
        categoryName: category ?? 'Groceries',
        categoryIcon: 'groceries',
        categoryColor: 0,
        amount: amount,
        type: TransactionType.expense,
        date: date,
      );

  BudgetProgress progressOf(Budget b, List<Transaction> transactions) =>
      BudgetProgress.forPeriod([b], transactions, start, end).single;

  group('Budget rollover', () {
    final history = [
      spend(700, DateTime(2026, 10, 30)), // 25 Oct to 25 Nov: 300 left
      spend(1300, DateTime(2026, 10, 10)), // 25 Sep to 25 Oct: 300 over
      spend(200, DateTime(2026, 12, 1)), // this cycle
      spend(999, DateTime(2026, 10, 30), category: 'Fuel'),
    ];

    test('a budget that starts fresh carries nothing', () {
      final p = progressOf(budget(), history);

      expect(p.carried, 0);
      expect(p.limit, 1000);
      expect(p.remaining, 800);
    });

    test('carries what was left in the last cycle', () {
      final p = progressOf(
        budget(rolloverFrom: DateTime(2026, 10, 25)),
        history,
      );

      expect(p.carried, 300);
      expect(p.limit, 1300);
      expect(p.remaining, 1100);
    });

    test('adds up the cycles since it was switched on', () {
      // 25 Sep cycle: 1,300 spent (300 over). 25 Oct cycle: limit 700,
      // 700 spent, so nothing carries.
      final p = progressOf(
        budget(rolloverFrom: DateTime(2026, 9, 25)),
        history,
      );

      expect(p.carried, 0);
      expect(p.limit, 1000);
    });

    test('switched on this cycle, it carries nothing yet', () {
      final p = progressOf(budget(rolloverFrom: start), history);

      expect(p.carried, 0);
    });

    test('an overspend shrinks the next limit, never below zero', () {
      final p = progressOf(budget(rolloverFrom: DateTime(2026, 10, 25)), [
        spend(2500, DateTime(2026, 11, 1)),
        spend(50, DateTime(2026, 12, 1)),
      ]);

      expect(p.carried, -1500);
      expect(p.limit, 0);
      expect(p.isOverLimit, isTrue);
      expect(p.overBy, 50);
      expect(p.percentUsed, greaterThan(1));
    });

    test('a quiet cycle carries the whole limit', () {
      final p = progressOf(
        budget(rolloverFrom: DateTime(2026, 10, 25)),
        const [],
      );

      expect(p.carried, 1000);
      expect(p.limit, 2000);
    });

    test('looks back at most two years', () {
      final p = progressOf(
        budget(rolloverFrom: DateTime(2020, 1, 25), limit: 10),
        const [],
      );

      expect(p.carried, 10.0 * BudgetProgress.maxCarryCycles);
    });
  });
}
