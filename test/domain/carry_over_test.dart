import 'package:flutter_expensetracker/domain/models/carry_over.dart';
import 'package:flutter_expensetracker/domain/models/pay_cycle.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_expensetracker/domain/models/transfer.dart';
import 'package:flutter_expensetracker/domain/models/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cash = Wallet(
    id: 'c',
    name: 'Cash',
    kind: WalletKind.cash,
    openingBalance: 100,
  );
  const momo = Wallet(id: 'm', name: 'MoMo', kind: WalletKind.mobileMoney);
  final cycle = PayCycle.containing(DateTime(2026, 11, 29), 25);

  Transaction tx(
    String wallet,
    double amount,
    TransactionType type,
    DateTime date,
  ) => Transaction(
    id: '$wallet$amount$date',
    title: 'x',
    categoryName: 'x',
    categoryIcon: 'other',
    categoryColor: 0,
    amount: amount,
    type: type,
    date: date,
    walletId: wallet,
  );

  test('is null when nothing was recorded before the cycle', () {
    final carry = CarryOver.compute(
      cycle: cycle,
      wallets: [cash],
      transactions: [
        tx('c', 20, TransactionType.expense, DateTime(2026, 11, 26)),
      ],
      transfers: const [],
    );
    expect(carry, isNull);
  });

  test('counts what was held at payday and compares with the cycle before', () {
    final carry = CarryOver.compute(
      cycle: cycle,
      wallets: [cash, momo],
      transactions: [
        // Cycle 25 Sep to 25 Oct.
        tx('m', 500, TransactionType.income, DateTime(2026, 10, 1)),
        // Last cycle, 25 Oct to 25 Nov.
        tx('m', 1000, TransactionType.income, DateTime(2026, 10, 25)),
        tx('c', 300, TransactionType.expense, DateTime(2026, 11, 24, 23)),
        // This cycle: not carried.
        tx('c', 50, TransactionType.expense, DateTime(2026, 11, 25)),
      ],
      transfers: [
        Transfer(
          id: 't',
          fromWalletId: 'm',
          toWalletId: 'c',
          amount: 200,
          date: DateTime(2026, 11, 1),
        ),
      ],
    )!;

    expect(carry.amount, 100 + 500 + 1000 - 300);
    expect(carry.previous, 100 + 500);
    expect(carry.change, 700);
  });

  test('has no change when the cycle before was empty', () {
    final carry = CarryOver.compute(
      cycle: cycle,
      wallets: [cash],
      transactions: [
        tx('c', 40, TransactionType.expense, DateTime(2026, 11, 1)),
      ],
      transfers: const [],
    )!;
    expect(carry.amount, 60);
    expect(carry.previous, isNull);
    expect(carry.change, isNull);
  });
}
