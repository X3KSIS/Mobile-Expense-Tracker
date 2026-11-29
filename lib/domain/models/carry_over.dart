import 'pay_cycle.dart';
import 'transaction.dart';
import 'transfer.dart';
import 'wallet.dart';
import 'wallet_balances.dart';

/// The money still held when this pay cycle started: what the last cycle
/// left over and carried into this one. Nothing resets on payday; wallet
/// balances simply run on.
class CarryOver {
  const CarryOver({required this.amount, this.previous});

  /// Held across wallets at the start of this cycle.
  final double amount;

  /// Held at the start of the cycle before, or null when nothing had been
  /// recorded by then.
  final double? previous;

  /// How much the last cycle added to (or took from) the money held: its
  /// income less its spending. Null without [previous].
  double? get change => previous == null ? null : amount - previous!;

  /// Works out the carry-over into [cycle], or null when nothing was
  /// recorded before it started (a first cycle has nothing to carry).
  static CarryOver? compute({
    required PayCycle cycle,
    required List<Wallet> wallets,
    required List<Transaction> transactions,
    required List<Transfer> transfers,
  }) {
    double? heldAt(DateTime start) {
      final before = [
        for (final t in transactions)
          if (t.date.isBefore(start)) t,
      ];
      if (before.isEmpty) return null;
      return WalletBalance.total(
        WalletBalance.compute(wallets, before, [
          for (final t in transfers)
            if (t.date.isBefore(start)) t,
        ]),
      );
    }

    final amount = heldAt(cycle.start);
    if (amount == null) return null;
    final last = PayCycle.containing(
      DateTime(cycle.start.year, cycle.start.month, cycle.start.day - 1),
      cycle.start.day,
    );
    return CarryOver(amount: amount, previous: heldAt(last.start));
  }

  @override
  bool operator ==(Object other) =>
      other is CarryOver &&
      other.amount == amount &&
      other.previous == previous;

  @override
  int get hashCode => Object.hash(amount, previous);
}
