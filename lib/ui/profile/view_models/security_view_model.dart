import 'package:flutter/foundation.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../data/repositories/transaction/transaction_repository.dart';
import '../../../data/repositories/wallet/wallet_repository.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';
import '../../auth/view_models/auth_error_message.dart';

typedef PasswordChange = ({String current, String next});

/// Changes the signed-in user's password, and the two things that can't
/// be undone, each confirmed with the password: clearing the history and
/// deleting the account.
class SecurityViewModel extends ChangeNotifier {
  SecurityViewModel({
    required this._authRepository,
    required this._transactionRepository,
    required this._walletRepository,
  }) {
    changePassword = Command1<void, PasswordChange>(_changePassword);
    clearHistory = Command1<void, String>(_clearHistory);
    deleteAccount = Command1<void, String>(_deleteAccount);
  }

  final AuthRepository _authRepository;
  final TransactionRepository _transactionRepository;
  final WalletRepository _walletRepository;

  late final Command1<void, PasswordChange> changePassword;

  /// Deletes every transaction and transfer, given the password.
  late final Command1<void, String> clearHistory;

  /// Deletes the account and all its data, given the password, then signs
  /// out.
  late final Command1<void, String> deleteAccount;

  /// The signed-in email, shown for context.
  String get email => _authRepository.currentUser?.email ?? '';

  /// Message for the last failed change, or null.
  String? get errorMessage => commandErrorMessage(changePassword);

  /// Message for the last failed Clear history, or null.
  String? get clearHistoryError => commandErrorMessage(clearHistory);

  /// Message for the last failed Delete account, or null.
  String? get deleteAccountError => commandErrorMessage(deleteAccount);

  void clearError() => changePassword.clearResult();

  Future<Result<void>> _changePassword(PasswordChange change) =>
      _authRepository.changePassword(
        currentPassword: change.current,
        newPassword: change.next,
      );

  Future<Result<void>> _clearHistory(String password) async {
    final confirmed = await _authRepository.confirmPassword(password);
    if (confirmed is Error<void>) return confirmed;
    final transactions = await _transactionRepository.clearHistory();
    if (transactions is Error<void>) return transactions;
    return _walletRepository.clearTransfers();
  }

  Future<Result<void>> _deleteAccount(String password) =>
      _authRepository.deleteAccount(password: password);

  @override
  void dispose() {
    changePassword.dispose();
    clearHistory.dispose();
    deleteAccount.dispose();
    super.dispose();
  }
}
