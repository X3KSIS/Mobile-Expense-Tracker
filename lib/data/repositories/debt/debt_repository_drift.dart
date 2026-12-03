import 'package:drift/drift.dart';

import '../../../domain/models/debt.dart';
import '../../../utils/ids.dart';
import '../../../utils/result.dart';
import '../../services/database/app_database.dart';
import '../../services/database/mappers.dart';
import '../../services/database/table_watcher.dart';
import 'debt_repository.dart';

/// [DebtRepository] stored in the on-device database and synced to
/// Supabase. Deleting marks rows deleted so the removal syncs too.
class DebtRepositoryDrift extends DebtRepository with TableWatcher {
  DebtRepositoryDrift(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    watchTables(_db, [_db.debts, _db.debtPayments]);
  }

  final AppDatabase _db;
  final DateTime Function() _clock;

  @override
  Future<Result<List<Debt>>> getDebts() => guard(() async {
    final rows =
        await (_db.select(_db.debts)
              ..where((d) => d.deleted.equals(false))
              ..orderBy([(d) => OrderingTerm.asc(d.startedAt)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  });

  @override
  Future<Result<Debt>> saveDebt(Debt debt) => guard(() async {
    final person = debt.person.trim();
    if (person.isEmpty) throw Exception('Missing name');
    if (debt.amount <= 0) throw Exception('Invalid amount');
    final saved = debt.copyWith(
      id: debt.id.isEmpty ? newId() : debt.id,
      person: person,
    );
    await _db
        .into(_db.debts)
        .insertOnConflictUpdate(saved.toCompanion(modifiedAt: _clock()));
    return saved;
  });

  @override
  Future<Result<void>> deleteDebt(String id) => guard(() async {
    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(_db.debts)..where((d) => d.id.equals(id))).write(
        DebtsCompanion(
          deleted: const Value(true),
          dirty: const Value(true),
          modifiedAt: Value(now),
        ),
      );
      await (_db.update(
        _db.debtPayments,
      )..where((p) => p.debtId.equals(id) & p.deleted.equals(false))).write(
        DebtPaymentsCompanion(
          deleted: const Value(true),
          dirty: const Value(true),
          modifiedAt: Value(now),
        ),
      );
    });
  });

  @override
  Future<Result<List<DebtPayment>>> getPayments() => guard(() async {
    final rows =
        await (_db.select(_db.debtPayments)
              ..where((p) => p.deleted.equals(false))
              ..orderBy([(p) => OrderingTerm.desc(p.date)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  });

  @override
  Future<Result<DebtPayment>> addPayment(DebtPayment payment) =>
      guard(() async {
        if (payment.amount <= 0) throw Exception('Invalid amount');
        final saved = DebtPayment(
          id: newId(),
          debtId: payment.debtId,
          amount: payment.amount,
          date: payment.date,
          note: payment.note,
        );
        await _db
            .into(_db.debtPayments)
            .insert(saved.toCompanion(modifiedAt: _clock()));
        return saved;
      });

  @override
  Future<Result<void>> deletePayment(String id) => guard(() async {
    await (_db.update(_db.debtPayments)..where((p) => p.id.equals(id))).write(
      DebtPaymentsCompanion(
        deleted: const Value(true),
        dirty: const Value(true),
        modifiedAt: Value(_clock()),
      ),
    );
  });
}
