import 'package:flutter/foundation.dart';

import '../../../data/repositories/app_lock/app_lock_repository.dart';
import '../../../data/repositories/debt/debt_repository.dart';
import '../../../data/repositories/settings/settings_repository.dart';
import '../../../domain/models/debt.dart';
import '../../../utils/command.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';

/// What the debt sheet submits. [debt] is null when adding.
typedef DebtInput = ({
  Debt? debt,
  DebtDirection direction,
  String person,
  String amount,
  DateTime startedAt,
  DateTime? dueDate,
  String note,
});

/// What the repayment sheet submits.
typedef PaymentInput = ({
  String debtId,
  String amount,
  DateTime date,
  String note,
});

/// State for the Debts page: money the user owes and is owed, behind the
/// phone's fingerprint or screen lock. Shows what is left on each debt,
/// records repayments, and settles debts.
///
/// Only shown while debt tracking is on ([isEnabled]). It starts locked
/// every time the page opens, and locks again when the app leaves the
/// screen ([lock]).
class DebtsViewModel extends ChangeNotifier {
  DebtsViewModel({
    required this._debtRepository,
    required this._settingsRepository,
    required this._appLockRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _debtRepository.addListener(_onDataChanged);
    _settingsRepository.addListener(_notify);
    load = Command0<void>(_load)..execute();
    unlock = Command0<void>(_unlock);
    save = Command1<void, DebtInput>(_save);
    delete = Command1<void, String>(_debtRepository.deleteDebt);
    pay = Command1<void, PaymentInput>(_pay);
    deletePayment = Command1<void, String>(_debtRepository.deletePayment);
    settle = Command1<void, String>(_settle);
    reopen = Command1<void, String>(_reopen);
  }

  final DebtRepository _debtRepository;
  final SettingsRepository _settingsRepository;
  final AppLockRepository _appLockRepository;
  final DateTime Function() _clock;

  late final Command0<void> load;

  /// Asks for the fingerprint or screen lock and shows the debts.
  late final Command0<void> unlock;

  /// Adds or edits a debt.
  late final Command1<void, DebtInput> save;

  /// Removes a debt and its repayments.
  late final Command1<void, String> delete;

  /// Records a repayment.
  late final Command1<void, PaymentInput> pay;

  /// Removes a repayment recorded by mistake.
  late final Command1<void, String> deletePayment;

  /// Marks a debt settled with money still left (forgiven or written off).
  late final Command1<void, String> settle;

  /// Opens a debt marked settled again.
  late final Command1<void, String> reopen;

  List<DebtStanding> _all = const [];
  bool _unlocked = false;
  bool _loaded = false;
  bool _disposed = false;

  DateTime get now => _clock();

  bool get isLoading => load.running && !_loaded;

  bool get hasError => load.error && !_loaded;

  /// Whether debt tracking is switched on in Preferences.
  bool get isEnabled => _settingsRepository.debtsEnabled;

  /// Whether the debts may show.
  bool get isUnlocked => _unlocked;

  bool get isEmpty => _loaded && _all.isEmpty;

  /// Running debts the user owes, soonest due first.
  List<DebtStanding> get owing => _running(DebtDirection.iOwe);

  /// Running debts owed to the user, soonest due first.
  List<DebtStanding> get owed => _running(DebtDirection.owedToMe);

  /// Settled debts, most recently settled first.
  List<DebtStanding> get settled =>
      [
        for (final s in _all)
          if (s.isSettled) s,
      ]..sort(
        (a, b) => (b.settledAt ?? b.debt.startedAt).compareTo(
          a.settledAt ?? a.debt.startedAt,
        ),
      );

  /// What the user still owes, in total.
  double get totalOwing => owing.fold(0, (sum, s) => sum + s.remaining);

  /// What the user is still owed, in total.
  double get totalOwed => owed.fold(0, (sum, s) => sum + s.remaining);

  /// Running debts past their due date.
  int get overdueCount => _all.where((s) => s.isOverdueOn(now)).length;

  /// The debt with [id] and its repayments, or null once deleted.
  DebtStanding? standingOf(String id) =>
      _all.where((s) => s.debt.id == id).firstOrNull;

  List<DebtStanding> _running(DebtDirection direction) {
    final list = [
      for (final s in _all)
        if (!s.isSettled && s.debt.direction == direction) s,
    ];
    // Due dates first (soonest first), then the oldest.
    list.sort((a, b) {
      final ad = a.debt.dueDate;
      final bd = b.debt.dueDate;
      if (ad != null && bd != null) return ad.compareTo(bd);
      if (ad != null) return -1;
      if (bd != null) return 1;
      return a.debt.startedAt.compareTo(b.debt.startedAt);
    });
    return list;
  }

  /// Covers the debts again, e.g. when the app leaves the screen. Ignored
  /// while the fingerprint prompt itself is showing.
  void lock() {
    if (!_unlocked || unlock.running) return;
    _unlocked = false;
    _notify();
  }

  /// What to tell the user when unlocking fails, or null when the prompt
  /// was just closed.
  static String? unlockMessageFor(Object? error) => switch (error) {
    AppLockException(problem: AppLockProblem.cancelled) => null,
    AppLockException(problem: AppLockProblem.noScreenLock) =>
      'Set a fingerprint or screen lock on your phone first: debts open '
          'only with it.',
    AppLockException(problem: AppLockProblem.lockedOut) =>
      'Too many tries. Wait a moment, then try again.',
    _ => "That didn't work. Try again.",
  };

  String? validatePerson(String? value) =>
      (value ?? '').trim().isEmpty ? 'Who is it with?' : null;

  String? validateAmount(String? value) {
    final amount = parseAmount(value ?? '');
    if (amount == null) return 'Enter an amount';
    if (amount <= 0) return 'Amount must be more than zero';
    return null;
  }

  bool _reloadAgain = false;

  /// Reloads, or, when a load is already running (it may have read the
  /// data before this change), loads once more after it.
  void _onDataChanged() {
    if (_disposed) return;
    if (load.running) {
      _reloadAgain = true;
      return;
    }
    load.execute().then((_) {
      if (_reloadAgain && !_disposed) {
        _reloadAgain = false;
        _onDataChanged();
      }
    });
  }

  Future<Result<void>> _load() async {
    final results = await (
      _debtRepository.getDebts(),
      _debtRepository.getPayments(),
    ).wait;
    switch (results) {
      case (Ok(value: final debts), Ok(value: final payments)):
        _all = DebtStanding.of(debts, payments);
        _loaded = true;
        _notify();
        return const Result.ok(null);
      case (Error(:final error), _) || (_, Error(:final error)):
        _notify();
        return Result.error(error);
    }
  }

  Future<Result<void>> _unlock() async {
    final result = await _appLockRepository.confirm();
    if (result case Ok()) {
      _unlocked = true;
      _notify();
    }
    return result;
  }

  Future<Result<void>> _save(DebtInput input) async {
    final person = input.person.trim();
    final amount = parseAmount(input.amount);
    if (person.isEmpty || amount == null || amount <= 0) {
      return Result.error(Exception('Invalid debt'));
    }
    final note = input.note.trim();
    final existing = input.debt;
    final debt =
        existing?.copyWith(
          person: person,
          direction: input.direction,
          amount: amount,
          startedAt: input.startedAt,
          dueDate: input.dueDate,
          clearDueDate: input.dueDate == null,
          note: note.isEmpty ? null : note,
          clearNote: note.isEmpty,
        ) ??
        Debt(
          id: '',
          person: person,
          direction: input.direction,
          amount: amount,
          startedAt: input.startedAt,
          dueDate: input.dueDate,
          note: note.isEmpty ? null : note,
        );
    final result = await _debtRepository.saveDebt(debt);
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _pay(PaymentInput input) async {
    final amount = parseAmount(input.amount);
    if (amount == null || amount <= 0) {
      return Result.error(Exception('Invalid amount'));
    }
    final note = input.note.trim();
    final result = await _debtRepository.addPayment(
      DebtPayment(
        id: '',
        debtId: input.debtId,
        amount: amount,
        date: input.date,
        note: note.isEmpty ? null : note,
      ),
    );
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _settle(String id) async {
    final standing = standingOf(id);
    if (standing == null) return Result.error(Exception('No such debt'));
    final result = await _debtRepository.saveDebt(
      standing.debt.copyWith(closedAt: _clock()),
    );
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _reopen(String id) async {
    final standing = standingOf(id);
    if (standing == null) return Result.error(Exception('No such debt'));
    final result = await _debtRepository.saveDebt(
      standing.debt.copyWith(reopen: true),
    );
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debtRepository.removeListener(_onDataChanged);
    _settingsRepository.removeListener(_notify);
    load.dispose();
    unlock.dispose();
    save.dispose();
    delete.dispose();
    pay.dispose();
    deletePayment.dispose();
    settle.dispose();
    reopen.dispose();
    super.dispose();
  }
}
