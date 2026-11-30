import 'package:flutter_expensetracker/data/repositories/auth/auth_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/transaction/transaction_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/wallet/wallet_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_expensetracker/domain/models/transfer.dart';
import 'package:flutter_expensetracker/ui/profile/view_models/security_view_model.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  late AuthRepositoryLocalFake auth;
  late TransactionRepositoryLocalFake transactions;
  late WalletRepositoryLocalFake wallets;
  late SecurityViewModel vm;

  setUp(() {
    auth = instantAuthRepository(signedIn: true);
    transactions = instantTransactionRepository();
    wallets = instantWalletRepository();
    vm = SecurityViewModel(
      authRepository: auth,
      transactionRepository: transactions,
      walletRepository: wallets,
    );
    addTearDown(vm.dispose);
  });

  Future<List<Transaction>> allTransactions() async =>
      (await transactions.getTransactions() as Ok<List<Transaction>>).value;

  Future<List<Transfer>> allTransfers() async =>
      (await wallets.getTransfers() as Ok<List<Transfer>>).value;

  test('changes the password once the current one is right', () async {
    await vm.changePassword.execute((current: 'wrong', next: 'newpass2026'));
    expect(vm.errorMessage, contains("current password isn't right"));

    await vm.changePassword.execute((
      current: 'kwacha2026',
      next: 'kwacha2026',
    ));
    expect(vm.errorMessage, contains('different'));

    await vm.changePassword.execute((
      current: 'kwacha2026',
      next: 'newpass2026',
    ));
    expect(vm.changePassword.completed, isTrue);
    expect(auth.currentPassword, 'newpass2026');
  });

  group('clear history', () {
    test('a wrong password clears nothing', () async {
      final before = (await allTransactions()).length;
      expect(before, isPositive);

      await vm.clearHistory.execute('wrong');

      expect(vm.clearHistoryError, contains("password isn't right"));
      expect(await allTransactions(), hasLength(before));
      expect(await allTransfers(), isNotEmpty);
    });

    test('the password clears transactions and transfers', () async {
      await vm.clearHistory.execute('kwacha2026');

      expect(vm.clearHistory.completed, isTrue);
      expect(await allTransactions(), isEmpty);
      expect(await allTransfers(), isEmpty);
      expect(auth.isAuthenticated, isTrue, reason: 'still signed in');
    });
  });

  group('delete account', () {
    test('a wrong password deletes nothing', () async {
      await vm.deleteAccount.execute('wrong');

      expect(vm.deleteAccountError, contains("password isn't right"));
      expect(auth.accountDeleted, isFalse);
      expect(auth.isAuthenticated, isTrue);
    });

    test('the password deletes the account and signs out', () async {
      await vm.deleteAccount.execute('kwacha2026');

      expect(vm.deleteAccount.completed, isTrue);
      expect(auth.accountDeleted, isTrue);
      expect(auth.isAuthenticated, isFalse);
    });
  });
}
