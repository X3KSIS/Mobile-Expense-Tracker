import 'package:flutter_expensetracker/data/repositories/category/default_categories.dart';
import 'package:flutter_expensetracker/data/repositories/settings/settings_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/transaction_draft.dart';
import 'package:flutter_expensetracker/domain/models/wallet.dart';
import 'package:flutter_expensetracker/ui/wallets/view_models/wallets_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  final now = DateTime(2026, 11, 25, 15);

  WalletsViewModel build() {
    final viewModel = WalletsViewModel(
      walletRepository: instantWalletRepository(now: now),
      transactionRepository: instantTransactionRepository(now: now),
      categoryRepository: instantCategoryRepository(),
      clock: () => now,
    );
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  double balanceOf(WalletsViewModel vm, String name) =>
      vm.balances.firstWhere((b) => b.wallet.name == name).balance;

  group('WalletsViewModel', () {
    test('loads wallets, balances, the total and transfers', () async {
      final vm = build();
      await vm.load.execute();

      expect(vm.wallets.map((w) => w.name), ['Cash', 'MTN MoMo', 'Zanaco']);
      expect(
        vm.total,
        vm.balances.fold<double>(0, (sum, b) => sum + b.balance),
      );
      expect(vm.recentTransfers, hasLength(vm.recentTransferLimit));
      expect(vm.recentTransfers.first.from, 'Zanaco');
      expect(vm.canTransfer, isTrue);
    });

    test('moving money shifts balances and records the charge', () async {
      final vm = build();
      await vm.load.execute();
      final momo = balanceOf(vm, 'MTN MoMo');
      final cash = balanceOf(vm, 'Cash');
      final total = vm.total;

      await vm.transfer.execute((
        fromWalletId: 'w-momo',
        toWalletId: 'w-cash',
        amount: '300',
        fee: '8.50',
        note: 'Agent',
      ));
      await vm.load.execute();

      expect(vm.transfer.completed, isTrue);
      expect(balanceOf(vm, 'MTN MoMo'), momo - 308.5);
      expect(balanceOf(vm, 'Cash'), cash + 300);
      // Only the charge leaves the user's money.
      expect(vm.total, total - 8.5);
      expect(vm.recentTransfers.first.to, 'Cash');
    });

    test('refuses a transfer to the same wallet', () async {
      final vm = build();
      await vm.load.execute();

      await vm.transfer.execute((
        fromWalletId: 'w-cash',
        toWalletId: 'w-cash',
        amount: '10',
        fee: '',
        note: '',
      ));
      expect(vm.transfer.error, isTrue);
    });

    test('adds a wallet with its opening balance', () async {
      final vm = build();
      await vm.load.execute();

      await vm.saveWallet.execute((
        wallet: null,
        name: ' Airtel Money ',
        kind: WalletKind.mobileMoney,
        openingBalance: '1,200',
      ));
      await vm.load.execute();

      expect(balanceOf(vm, 'Airtel Money'), 1200);
    });

    test('shows what went out of each wallet this cycle', () async {
      final vm = build();
      await vm.load.execute();

      // The sample month spends 7,680 across the wallets.
      expect(vm.cycle.isCalendarMonth, isTrue);
      expect(vm.cycleSpent, 7680);
      final shares = vm.wallets.map((w) => vm.shareOf(w.id));
      expect(shares.fold<double>(0, (a, b) => a + b), closeTo(1, 0.0001));
      final payments = vm.wallets.fold<int>(
        0,
        (sum, w) => sum + vm.spendingOf(w.id).payments,
      );
      expect(payments, 8);
    });

    test(
      'a transfer charge counts as charges from the sending wallet',
      () async {
        final vm = build();
        await vm.load.execute();
        final zanaco = vm.wallets.firstWhere((w) => w.name == 'Zanaco').id;
        final momo = vm.wallets.firstWhere((w) => w.name == 'MTN MoMo').id;
        expect(vm.cycleFees, 0);

        await vm.transfer.execute((
          fromWalletId: zanaco,
          toWalletId: momo,
          amount: '300',
          fee: '12.50',
          note: '',
        ));
        await vm.load.execute();

        expect(vm.cycleFees, 12.5);
        expect(vm.spendingOf(zanaco).fees, 12.5);
      },
    );

    test('runs from payday when one is set', () async {
      final vm = WalletsViewModel(
        walletRepository: instantWalletRepository(now: now),
        transactionRepository: instantTransactionRepository(now: now),
        categoryRepository: instantCategoryRepository(),
        settingsRepository: SettingsRepositoryLocalFake(payday: 20),
        clock: () => now,
      );
      addTearDown(vm.dispose);
      await vm.load.execute();
      expect(vm.cycle.start, DateTime(2026, 11, 20));
      expect(vm.cycle.isCalendarMonth, isFalse);
    });

    test('validates the forms', () {
      final vm = build();
      expect(vm.validateName('  '), isNotNull);
      expect(vm.validateOpeningBalance(''), isNull);
      expect(vm.validateOpeningBalance('abc'), isNotNull);
      expect(vm.validateTransferAmount('0'), isNotNull);
      expect(vm.validateFee(''), isNull);
      expect(vm.validateFee('5'), isNull);
    });
    test('carries over what was held at the start of the cycle', () async {
      final transactions = instantTransactionRepository(now: now);
      final vm = WalletsViewModel(
        walletRepository: instantWalletRepository(now: now),
        transactionRepository: transactions,
        categoryRepository: instantCategoryRepository(),
        clock: () => now,
      );
      addTearDown(vm.dispose);
      await vm.load.execute();
      final carried = vm.carryOver;
      expect(carried, isNotNull);

      // Spending today comes out of this cycle, not the carry-over.
      await transactions.addTransaction(
        TransactionDraft(
          title: 'Spar',
          amount: 120,
          category: DefaultCategories.groceries,
          date: now,
          walletId: 'w-cash',
        ),
      );
      await vm.load.execute();
      expect(vm.carryOver, carried);
    });
  });
}
