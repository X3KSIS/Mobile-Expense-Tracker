import 'transaction.dart';

/// What went out of one wallet over a period: everything spent, how many
/// payments, and how much of it was charges.
class WalletSpending {
  const WalletSpending({
    required this.spent,
    required this.payments,
    required this.fees,
  });

  static const WalletSpending none = WalletSpending(
    spent: 0,
    payments: 0,
    fees: 0,
  );

  /// Everything spent from the wallet, charges included.
  final double spent;

  /// How many expenses.
  final int payments;

  /// Spent on charges (transfer, withdrawal and bank fees).
  final double fees;

  /// Spending from each wallet (by id) for expenses dated from [start] up
  /// to but not including [end]. Expenses under [feesCategoryName] also
  /// count as [fees]. Wallets with no spending are left out.
  static Map<String, WalletSpending> compute(
    Iterable<Transaction> transactions, {
    required DateTime start,
    required DateTime end,
    String? feesCategoryName,
  }) {
    final result = <String, WalletSpending>{};
    for (final t in transactions) {
      if (t.isIncome || t.date.isBefore(start) || !t.date.isBefore(end)) {
        continue;
      }
      final before = result[t.walletId] ?? none;
      result[t.walletId] = WalletSpending(
        spent: before.spent + t.amount,
        payments: before.payments + 1,
        fees: before.fees + (t.categoryName == feesCategoryName ? t.amount : 0),
      );
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is WalletSpending &&
      other.spent == spent &&
      other.payments == payments &&
      other.fees == fees;

  @override
  int get hashCode => Object.hash(spent, payments, fees);
}
