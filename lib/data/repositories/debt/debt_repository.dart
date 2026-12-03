import 'package:flutter/foundation.dart';

import '../../../domain/models/debt.dart';
import '../../../utils/result.dart';

/// Source of truth for debts: money the user owes and is owed, and the
/// repayments. Notifies after every change.
abstract class DebtRepository extends ChangeNotifier {
  /// Every debt, running and settled, oldest first.
  Future<Result<List<Debt>>> getDebts();

  /// Adds [debt] when its id is empty, otherwise replaces the debt with
  /// the same id.
  Future<Result<Debt>> saveDebt(Debt debt);

  /// Removes the debt and its repayments.
  Future<Result<void>> deleteDebt(String id);

  /// Every repayment, of every debt.
  Future<Result<List<DebtPayment>>> getPayments();

  /// Records a repayment (its id is ignored and a new one given).
  Future<Result<DebtPayment>> addPayment(DebtPayment payment);

  /// Removes one repayment, e.g. one recorded by mistake.
  Future<Result<void>> deletePayment(String id);
}
