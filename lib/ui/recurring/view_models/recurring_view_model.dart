import 'package:flutter/foundation.dart';

import '../../../data/repositories/bill/bill_repository.dart';
import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/bill_match.dart';
import '../../../domain/models/recurring_payment.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// State for the Regular payments page: the user's bills, plus the
/// subscriptions, bills and regular spending found in the history that
/// aren't bills yet, what it all costs a month, and what is due soon.
/// Reloads when transactions or bills change.
class RecurringViewModel extends ChangeNotifier {
  RecurringViewModel({
    required this._transactionRepository,
    this._billRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _transactionRepository.addListener(_onTransactionsChanged);
    _billRepository?.addListener(_onTransactionsChanged);
    load = Command0<void>(_load)..execute();
  }

  final TransactionRepository _transactionRepository;

  /// The user's bills; none without it.
  final BillRepository? _billRepository;
  final DateTime Function() _clock;

  late final Command0<void> load;

  List<RecurringPayment> _payments = const [];
  List<Bill> _bills = const [];
  bool _loaded = false;
  bool _disposed = false;

  DateTime get now => _clock();

  /// Repeat payments found in the spending that aren't bills yet,
  /// largest monthly cost first.
  List<RecurringPayment> get payments => _payments;

  /// The bills the user set up, soonest due first.
  List<Bill> get bills => _bills;

  /// What [bills] cost in an average month.
  double get billsMonthlyTotal => BillMatch.monthlyTotal(_bills);

  /// How many regular payments there are, bills included.
  int get count => _payments.length + _bills.length;

  /// Due within a few days, or late, soonest first.
  List<RecurringPayment> get dueSoon =>
      _payments.where((p) => p.status != RecurringStatus.upcoming).toList()
        ..sort((a, b) => a.nextDue.compareTo(b.nextDue));

  List<RecurringPayment> ofKind(RecurringKind kind) =>
      _payments.where((p) => p.kind == kind).toList(growable: false);

  /// What everything here costs in an average month, bills included.
  double get monthlyTotal =>
      RecurringPayments.monthlyTotal(_payments) + billsMonthlyTotal;

  double monthlyTotalOf(RecurringKind kind) =>
      RecurringPayments.monthlyTotal(ofKind(kind));

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  bool get isEmpty => _loaded && _payments.isEmpty && _bills.isEmpty;

  void _onTransactionsChanged() {
    if (!_disposed) load.execute();
  }

  Future<Result<void>> _load() async {
    final (result, bills) = await (
      _transactionRepository.getTransactions(),
      _billRepository?.getBills() ?? Future.value(const Result.ok(<Bill>[])),
    ).wait;
    if (bills case Ok(:final value)) _bills = value;
    switch (result) {
      case Ok(:final value):
        _payments = BillMatch.withoutBills(
          RecurringPayments.detect(value, _clock()),
          _bills,
        );
        _loaded = true;
        _notify();
        return const Result.ok(null);
      case Error(:final error):
        _notify();
        return Result.error(error);
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _transactionRepository.removeListener(_onTransactionsChanged);
    _billRepository?.removeListener(_onTransactionsChanged);
    load.dispose();
    super.dispose();
  }
}
