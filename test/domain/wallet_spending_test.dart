import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_expensetracker/domain/models/wallet_spending.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Transaction t(
    String wallet,
    double amount,
    DateTime date, {
    String category = 'Groceries',
    TransactionType type = TransactionType.expense,
  }) => Transaction(
    id: '$wallet-$amount-$date',
    title: 'x',
    categoryName: category,
    categoryIcon: 'other',
    categoryColor: 0,
    amount: amount,
    type: type,
    date: date,
    walletId: wallet,
  );

  final start = DateTime(2026, 11, 25);
  final end = DateTime(2026, 12, 25);

  test('adds up expenses and charges per wallet within the period', () {
    final spending = WalletSpending.compute(
      [
        t('momo', 200, DateTime(2026, 11, 26)),
        t('momo', 15, DateTime(2026, 11, 27), category: 'Fees & charges'),
        t('cash', 80, DateTime(2026, 12, 1)),
        // Outside the period, or income: not counted.
        t('cash', 999, DateTime(2026, 11, 24)),
        t('cash', 999, end),
        t('momo', 5000, DateTime(2026, 11, 28), type: TransactionType.income),
      ],
      start: start,
      end: end,
      feesCategoryName: 'Fees & charges',
    );

    expect(
      spending['momo'],
      const WalletSpending(spent: 215, payments: 2, fees: 15),
    );
    expect(
      spending['cash'],
      const WalletSpending(spent: 80, payments: 1, fees: 0),
    );
    expect(spending['bank'], isNull);
  });
}
