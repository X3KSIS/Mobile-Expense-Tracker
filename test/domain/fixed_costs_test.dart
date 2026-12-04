import 'package:flutter_expensetracker/domain/models/bill.dart';
import 'package:flutter_expensetracker/domain/models/budget.dart';
import 'package:flutter_expensetracker/domain/models/budget_progress.dart';
import 'package:flutter_expensetracker/domain/models/cycle_forecast.dart';
import 'package:flutter_expensetracker/domain/models/fixed_costs.dart';
import 'package:flutter_expensetracker/domain/models/pay_cycle.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 30, 12);
  final cycle = PayCycle.containing(now, 25); // 25 Nov to 25 Dec.

  Transaction spend(
    double amount,
    DateTime date, {
    String category = 'Groceries',
    String title = 'Shoprite',
  }) => Transaction(
    id: '$title$amount$date',
    title: title,
    categoryName: category,
    categoryIcon: 'other',
    categoryColor: 0,
    amount: amount,
    type: TransactionType.expense,
    date: date,
  );

  Budget budget(String name, double limit, {bool fixed = false}) => Budget(
    id: name,
    categoryName: name,
    categoryIcon: 'other',
    categoryColor: 0,
    limit: limit,
    fixed: fixed,
  );

  Bill bill(
    String name,
    double amount,
    DateTime due, {
    BillCadence cadence = BillCadence.monthly,
    String category = 'Entertainment',
  }) => Bill(
    id: name,
    name: name,
    amount: amount,
    categoryName: category,
    categoryIcon: 'other',
    categoryColor: 0,
    walletId: 'w-cash',
    cadence: cadence,
    nextDue: due,
    anchorDay: due.day,
  );

  group('BudgetProgress of a fixed budget', () {
    BudgetProgress progress(double spent) =>
        BudgetProgress(budget: budget('Rent', 3500, fixed: true), spent: spent);

    test('is not paid, part paid, then paid', () {
      expect(progress(0).paymentStatus, PaymentStatus.notPaid);
      expect(progress(0).toPay, 3500);
      expect(progress(1500).paymentStatus, PaymentStatus.partlyPaid);
      expect(progress(1500).toPay, 2000);
      expect(progress(3500).paymentStatus, PaymentStatus.paid);
      expect(progress(3500).toPay, 0);
    });

    test('counts a charge a little under as paid', () {
      // Within 5 %: an exchange rate moved.
      expect(progress(3400).paymentStatus, PaymentStatus.paid);
    });

    test('never warns or counts as over budget', () {
      final paid = progress(3600);
      expect(paid.needsAttention, isFalse);
      expect(paid.isOverLimit, isFalse);
      expect(BudgetProgress.topAlert([paid]), isNull);
    });

    test('has nothing to pay when spent day by day', () {
      final groceries = BudgetProgress(
        budget: budget('Groceries', 2000),
        spent: 500,
      );
      expect(groceries.toPay, 0);
    });
  });

  group('FixedCosts.toPay', () {
    test('adds what fixed budgets still need', () {
      final total = FixedCosts.toPay(
        cycle: cycle,
        budgets: [
          budget('Rent', 3500, fixed: true),
          budget('Netflix', 200, fixed: true),
          budget('Groceries', 2000),
        ],
        transactions: [
          spend(200, DateTime(2026, 11, 26), category: 'Netflix'),
          spend(800, DateTime(2026, 11, 27)),
        ],
      );
      // Rent unpaid; Netflix paid; groceries are day to day.
      expect(total, 3500);
    });

    test('adds bills due before payday, overdue ones too', () {
      final total = FixedCosts.toPay(
        cycle: cycle,
        budgets: const [],
        transactions: const [],
        bills: [
          bill('Spotify', 60, DateTime(2026, 12, 5)),
          bill('DStv', 400, DateTime(2026, 11, 28)), // Overdue.
          bill('School fees', 2500, DateTime(2027, 1, 10)), // After payday.
        ],
      );
      expect(total, 460);
    });

    test('counts a weekly bill each time it falls due', () {
      final total = FixedCosts.toPay(
        cycle: cycle,
        budgets: const [],
        transactions: const [],
        bills: [
          bill(
            'Bus pass',
            50,
            DateTime(2026, 12, 1),
            cadence: BillCadence.weekly,
          ),
        ],
      );
      // 1, 8, 15 and 22 December.
      expect(total, 200);
    });

    test("doesn't count a bill twice when a fixed budget covers it", () {
      final total = FixedCosts.toPay(
        cycle: cycle,
        budgets: [budget('Housing', 3500, fixed: true)],
        transactions: const [],
        bills: [bill('Rent', 3500, DateTime(2026, 12, 1), category: 'Housing')],
      );
      expect(total, 3500);
    });
  });

  group('FixedCosts.isPayment', () {
    test('matches a fixed budget category or a bill name', () {
      final bills = [bill('DStv Compact', 400, DateTime(2026, 12, 5))];
      final fixed = FixedCosts.categories([
        budget('Rent', 3500, fixed: true),
        budget('Groceries', 2000),
      ]);

      bool isPayment(Transaction t) =>
          FixedCosts.isPayment(t, fixedCategories: fixed, bills: bills);

      expect(isPayment(spend(3500, now, category: 'Rent')), isTrue);
      expect(isPayment(spend(400, now, title: 'DSTV payment')), isTrue);
      expect(isPayment(spend(300, now)), isFalse);
    });
  });

  group('CycleForecast with fixed costs', () {
    test('keeps them aside and leaves them out of the daily average', () {
      final f = CycleForecast.compute(
        cycle: cycle,
        now: now,
        balance: 6000,
        toPay: 3500,
        transactions: [
          for (var d = 25; d <= 30; d++) spend(100, DateTime(2026, 11, d, 9)),
          spend(200, DateTime(2026, 11, 26), category: 'Netflix'),
        ],
        isFixedPayment: (t) => t.categoryName == 'Netflix',
      );
      expect(f.available, 2500);
      expect(f.safePerDay, 100); // 2,500 over 25 days.
      expect(f.averagePerDay, 100); // Netflix left out.
      expect(f.status, ForecastStatus.onTrack);
    });

    test('says when the bills need all of the money', () {
      final f = CycleForecast.compute(
        cycle: cycle,
        now: now,
        balance: 3000,
        toPay: 3500,
        transactions: const [],
      );
      expect(f.status, ForecastStatus.empty);
      expect(f.billsTakeItAll, isTrue);
      expect(f.safePerDay, 0);
    });
  });
}
