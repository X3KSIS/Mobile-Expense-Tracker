import 'pay_cycle.dart';
import 'transaction.dart';

/// Will the money last until payday?
enum ForecastStatus {
  /// At the current pace the money lasts past payday.
  onTrack,

  /// It runs out in the last few days before payday.
  tight,

  /// It runs out well before payday.
  short,

  /// Nothing left to spend.
  empty,
}

/// How much can be spent each day until payday, and whether the money
/// lasts at the current pace.
///
/// Costs paid in one go (rent, subscriptions) are not spread per day: what
/// is still to pay on them before payday is kept aside ([toPay]) before the
/// rest is spread over the days left, and payments of them are left out of
/// the daily average, so paying rent doesn't look like a costly day.
class CycleForecast {
  const CycleForecast({
    required this.cycle,
    required this.balance,
    required this.safePerDay,
    required this.averagePerDay,
    required this.runsOutOn,
    required this.status,
    this.toPay = 0,
  });

  /// Running out within this many days of payday counts as tight.
  static const int tightDays = 3;

  final PayCycle cycle;

  /// Money held now, across wallets.
  final double balance;

  /// Fixed costs (rent, subscriptions, bills) still to pay before payday,
  /// kept aside from what is safe to spend.
  final double toPay;

  /// What is left after [toPay], spread evenly over the days left,
  /// counting today.
  final double safePerDay;

  /// Average spent per day so far this cycle, leaving out fixed costs.
  final double averagePerDay;

  /// The day the money runs out at [averagePerDay], or null when nothing
  /// has been spent yet.
  final DateTime? runsOutOn;

  final ForecastStatus status;

  /// The next payday.
  DateTime get payday => cycle.end;

  /// [balance] less [toPay]: what is free for day-to-day spending.
  double get available => balance - toPay;

  /// Whether there is money, but the fixed costs still to pay need all of
  /// it.
  bool get billsTakeItAll => balance > 0 && available <= 0;

  /// Works out the forecast from the money held now and this cycle's
  /// expenses up to [now]. [toPay] is what fixed costs still need before
  /// payday; expenses for which [isFixedPayment] is true are left out of
  /// the daily average.
  factory CycleForecast.compute({
    required PayCycle cycle,
    required DateTime now,
    required double balance,
    required List<Transaction> transactions,
    double toPay = 0,
    bool Function(Transaction)? isFixedPayment,
  }) {
    final spent = transactions
        .where(
          (t) =>
              !t.isIncome &&
              cycle.contains(t.date) &&
              !t.date.isAfter(now) &&
              !(isFixedPayment?.call(t) ?? false),
        )
        .fold<double>(0, (sum, t) => sum + t.amount);
    final daysLeft = cycle.daysLeft(now);
    final average = spent / cycle.daysElapsed(now);
    final today = DateTime(now.year, now.month, now.day);
    final available = balance - toPay;

    DateTime? runsOut;
    if (available <= 0) {
      runsOut = today;
    } else if (average > 0) {
      runsOut = DateTime(
        today.year,
        today.month,
        today.day + (available / average).floor(),
      );
    }

    final ForecastStatus status;
    if (available <= 0) {
      status = ForecastStatus.empty;
    } else if (runsOut == null || !runsOut.isBefore(cycle.end)) {
      status = ForecastStatus.onTrack;
    } else if (cycle.end.difference(runsOut).inDays <= tightDays) {
      status = ForecastStatus.tight;
    } else {
      status = ForecastStatus.short;
    }

    return CycleForecast(
      cycle: cycle,
      balance: balance,
      toPay: toPay,
      safePerDay: available <= 0 ? 0 : available / daysLeft,
      averagePerDay: average,
      runsOutOn: runsOut,
      status: status,
    );
  }
}
