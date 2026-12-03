import '../../../domain/models/debt.dart';
import '../../../utils/result.dart';
import 'debt_repository.dart';

/// In-memory [DebtRepository] for tests.
class DebtRepositoryLocalFake extends DebtRepository {
  DebtRepositoryLocalFake({
    List<Debt> debts = const [],
    List<DebtPayment> payments = const [],
  }) : _debts = [...debts],
       _payments = [...payments];

  final List<Debt> _debts;
  final List<DebtPayment> _payments;
  int _nextId = 1;

  @override
  Future<Result<List<Debt>>> getDebts() async {
    final sorted = [..._debts]
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    return Result.ok(List.unmodifiable(sorted));
  }

  @override
  Future<Result<Debt>> saveDebt(Debt debt) async {
    if (debt.person.trim().isEmpty || debt.amount <= 0) {
      return Result.error(Exception('Invalid debt'));
    }
    final saved = debt.copyWith(
      id: debt.id.isEmpty ? 'debt-${_nextId++}' : debt.id,
      person: debt.person.trim(),
    );
    final index = _debts.indexWhere((d) => d.id == saved.id);
    if (index == -1) {
      _debts.add(saved);
    } else {
      _debts[index] = saved;
    }
    notifyListeners();
    return Result.ok(saved);
  }

  @override
  Future<Result<void>> deleteDebt(String id) async {
    _debts.removeWhere((d) => d.id == id);
    _payments.removeWhere((p) => p.debtId == id);
    notifyListeners();
    return const Result.ok(null);
  }

  @override
  Future<Result<List<DebtPayment>>> getPayments() async {
    final sorted = [..._payments]..sort((a, b) => b.date.compareTo(a.date));
    return Result.ok(List.unmodifiable(sorted));
  }

  @override
  Future<Result<DebtPayment>> addPayment(DebtPayment payment) async {
    if (payment.amount <= 0) {
      return Result.error(Exception('Invalid amount'));
    }
    final saved = DebtPayment(
      id: 'pay-${_nextId++}',
      debtId: payment.debtId,
      amount: payment.amount,
      date: payment.date,
      note: payment.note,
    );
    _payments.add(saved);
    notifyListeners();
    return Result.ok(saved);
  }

  @override
  Future<Result<void>> deletePayment(String id) async {
    _payments.removeWhere((p) => p.id == id);
    notifyListeners();
    return const Result.ok(null);
  }
}
