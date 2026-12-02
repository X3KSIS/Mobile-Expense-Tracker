import 'package:flutter_expensetracker/data/repositories/app_lock/app_lock_repository.dart';
import 'package:flutter_expensetracker/data/repositories/app_lock/app_lock_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/category/default_categories.dart';
import 'package:flutter_expensetracker/data/repositories/transaction/transaction_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/wallet/wallet_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/wishlist/wishlist_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/money_message.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_expensetracker/domain/models/wallet.dart';
import 'package:flutter_expensetracker/domain/models/wish_item.dart';
import 'package:flutter_expensetracker/ui/savings/view_models/savings_view_model.dart';
import 'package:flutter_expensetracker/ui/wallets/view_models/wallets_view_model.dart';
import 'package:flutter_expensetracker/ui/wishlist/view_models/wishlist_view_model.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  final now = DateTime(2026, 11, 25, 15);

  late WalletRepositoryLocalFake wallets;
  late TransactionRepositoryLocalFake transactions;
  late AppLockRepositoryLocalFake lock;
  late WishlistRepositoryLocalFake wishlist;

  setUp(() {
    wallets = instantWalletRepository(now: now);
    transactions = instantTransactionRepository(now: now);
    lock = AppLockRepositoryLocalFake();
    wishlist = WishlistRepositoryLocalFake();
  });

  SavingsViewModel savingsViewModel() {
    final vm = SavingsViewModel(
      walletRepository: wallets,
      transactionRepository: transactions,
      appLockRepository: lock,
      wishlistRepository: wishlist,
      clock: () => now,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  WalletsViewModel walletsViewModel() {
    final vm = WalletsViewModel(
      walletRepository: wallets,
      transactionRepository: transactions,
      categoryRepository: instantCategoryRepository(),
      clock: () => now,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  WishlistViewModel wishlistViewModel() {
    final vm = WishlistViewModel(
      wishlistRepository: wishlist,
      walletRepository: wallets,
      transactionRepository: transactions,
      categoryRepository: instantCategoryRepository(),
      appLockRepository: lock,
      clock: () => now,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  /// Lets reloads started by repository changes finish.
  Future<void> settle() => pumpEventQueue();

  /// Sets up savings holding [opening] and leaves it locked.
  Future<String> setUpSavings({double opening = 1000}) async {
    final saved = await wallets.saveWallet(
      Wallet(
        id: '',
        name: 'Savings',
        kind: WalletKind.savings,
        openingBalance: opening,
      ),
    );
    return (saved as Ok<Wallet>).value.id;
  }

  group('Savings', () {
    test('sets up only after the phone lock is confirmed', () async {
      final vm = savingsViewModel();
      await settle();
      await vm.load.execute();
      expect(vm.isSetUp, isFalse);

      lock.available = false;
      await vm.setUp.execute('500');
      expect(vm.setUp.error, isTrue);
      expect(vm.isSetUp, isFalse);

      lock.available = true;
      await vm.setUp.execute('500');
      await settle();
      await vm.load.execute();
      expect(vm.isSetUp, isTrue);
      expect(vm.isUnlocked, isTrue);
      expect(vm.balance, 500);
      expect(lock.prompts, 1);
    });

    test('opens locked and unlocks with the phone lock', () async {
      await setUpSavings(opening: 750);
      final vm = savingsViewModel();
      await settle();
      await vm.load.execute();
      expect(vm.isSetUp, isTrue);
      expect(vm.isUnlocked, isFalse);

      lock.problem = AppLockProblem.cancelled;
      await vm.unlock.execute();
      expect(vm.isUnlocked, isFalse);
      expect(
        SavingsViewModel.messageFor((vm.unlock.result! as Error).error),
        isNull,
      );

      lock.problem = null;
      await vm.unlock.execute();
      expect(vm.isUnlocked, isTrue);
      expect(vm.balance, 750);

      vm.lock();
      expect(vm.isUnlocked, isFalse);
    });

    test('moves money in and out and lists it', () async {
      await setUpSavings(opening: 0);
      final vm = savingsViewModel();
      await settle();
      await vm.load.execute();
      await vm.unlock.execute();

      await vm.move.execute((
        into: true,
        walletId: WalletRepositoryLocalFake.cashId,
        amount: '400',
        note: 'Put aside',
      ));
      await vm.move.execute((
        into: false,
        walletId: WalletRepositoryLocalFake.momoId,
        amount: '150',
        note: '',
      ));
      await settle();
      await vm.load.execute();

      expect(vm.balance, 250);
      expect(vm.history.map((e) => (e.title, e.amount)), [
        ('From Cash', 400.0),
        ('To MTN MoMo', -150.0),
      ]);
    });

    test('is kept out of the everyday wallets and their total', () async {
      final before = walletsViewModel();
      await before.load.execute();
      final total = before.total;

      final savingsId = await setUpSavings(opening: 5000);
      final vm = savingsViewModel();
      await settle();
      await vm.load.execute();
      await vm.unlock.execute();
      await vm.move.execute((
        into: true,
        walletId: WalletRepositoryLocalFake.cashId,
        amount: '100',
        note: '',
      ));

      final after = walletsViewModel();
      await after.load.execute();
      expect(after.wallets.any((w) => w.isSavings), isFalse);
      expect(after.savingsWallet?.id, savingsId);
      expect(after.total, total - 100);
      expect(after.transferTargets.last.id, savingsId);
      expect(
        after.recentTransfers.any(
          (e) =>
              e.transfer.toWalletId == savingsId ||
              e.transfer.fromWalletId == savingsId,
        ),
        isFalse,
      );
    });

    test('allows only one savings wallet', () async {
      await setUpSavings();
      final second = await wallets.saveWallet(
        const Wallet(id: '', name: 'More', kind: WalletKind.savings),
      );
      expect(second, isA<Error<Wallet>>());
    });
  });

  group('Move money from a withdrawal message', () {
    test('starts from the wallet the message came from, to Cash', () async {
      final vm = walletsViewModel();
      await settle();
      await vm.load.execute();

      final prefill = vm.prefillFor(
        const MoneyMessage(
          kind: MoneyMessageKind.withdrawal,
          amount: 1000,
          provider: 'Zanaco',
          providerKind: WalletKind.bank,
          fee: 12.5,
        ),
      );

      expect(prefill.fromWalletId, WalletRepositoryLocalFake.bankId);
      expect(prefill.toWalletId, WalletRepositoryLocalFake.cashId);
      expect(prefill.amount, 1000);
      expect(prefill.fee, 12.5);
    });

    test('falls back to a wallet of the same kind', () async {
      final vm = walletsViewModel();
      await settle();
      await vm.load.execute();

      final prefill = vm.prefillFor(
        const MoneyMessage(
          kind: MoneyMessageKind.withdrawal,
          amount: 200,
          provider: 'FNB',
          providerKind: WalletKind.bank,
        ),
      );

      expect(prefill.fromWalletId, WalletRepositoryLocalFake.bankId);
    });
  });

  group('Wishlist', () {
    WishItem phone() => WishItem(
      id: 'wish-phone',
      name: 'New phone',
      price: 2000,
      icon: 'electronics',
      addedAt: now.subtract(const Duration(days: 3)),
    );

    test('adds, edits and removes items', () async {
      final vm = wishlistViewModel();
      await settle();
      await vm.load.execute();
      expect(vm.isEmpty, isTrue);

      await vm.save.execute((
        item: null,
        name: 'Bicycle',
        price: '1,500',
        icon: 'bicycle',
        note: 'Game store',
      ));
      await settle();
      await vm.load.execute();
      final bike = vm.wanted.single;
      expect(
        (bike.name, bike.price, bike.note),
        ('Bicycle', 1500.0, 'Game store'),
      );

      await vm.save.execute((
        item: bike,
        name: 'Mountain bike',
        price: '1800',
        icon: 'bicycle',
        note: '',
      ));
      await settle();
      await vm.load.execute();
      expect(vm.wanted.single.name, 'Mountain bike');
      expect(vm.wanted.single.note, isNull);
      expect(vm.total, 1800);

      await vm.delete.execute(bike.id);
      await settle();
      await vm.load.execute();
      expect(vm.isEmpty, isTrue);
    });

    test('shows savings progress only after unlocking', () async {
      await setUpSavings(opening: 500);
      await wishlist.saveItem(phone());
      final vm = wishlistViewModel();
      await settle();
      await vm.load.execute();

      expect(vm.hasSavings, isTrue);
      expect(vm.isUnlocked, isFalse);

      await vm.unlock.execute();
      expect(vm.isUnlocked, isTrue);
      expect(vm.saved, 500);
      expect(vm.toGo(vm.wanted.single), 1500);
      expect(vm.wanted.single.coveredBy(vm.saved), 0.25);
    });

    test(
      'buying from savings asks for the lock and records the expense',
      () async {
        final savingsId = await setUpSavings(opening: 2500);
        await wishlist.saveItem(phone());
        final vm = wishlistViewModel();
        await settle();
        await vm.load.execute();
        final item = vm.wanted.single;

        lock.problem = AppLockProblem.cancelled;
        await vm.buy.execute((
          item: item,
          amount: '1950',
          walletId: savingsId,
          category: DefaultCategories.otherExpense,
        ));
        expect(vm.buy.error, isTrue);
        await settle();
        await vm.load.execute();
        expect(vm.bought, isEmpty);

        lock.problem = null;
        await vm.buy.execute((
          item: item,
          amount: '1950',
          walletId: savingsId,
          category: DefaultCategories.otherExpense,
        ));
        await settle();
        await vm.load.execute();

        expect(vm.wanted, isEmpty);
        final bought = vm.bought.single;
        expect(bought.boughtAt, now);
        final all =
            (await transactions.getTransactions() as Ok<List<Transaction>>)
                .value;
        final spent = all.firstWhere((t) => t.id == bought.transactionId);
        expect(
          (spent.title, spent.amount, spent.walletId),
          ('New phone', 1950.0, savingsId),
        );
        expect(vm.saved, 550);
      },
    );
  });
}
