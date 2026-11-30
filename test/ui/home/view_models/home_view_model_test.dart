import 'package:flutter_expensetracker/data/repositories/detected_payment/detected_payment_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/settings/settings_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/sync/sync_repository.dart';
import 'package:flutter_expensetracker/data/repositories/transaction/transaction_repository.dart';
import 'package:flutter_expensetracker/ui/home/view_models/home_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../testing/fakes/failing_transaction_repository.dart';
import '../../../testing/fakes/fake_repositories.dart';

void main() {
  HomeViewModel buildViewModel({TransactionRepository? transactions}) {
    final viewModel = HomeViewModel(
      transactionRepository: transactions ?? instantTransactionRepository(),
      budgetRepository: instantBudgetRepository(),
      authRepository: instantAuthRepository(signedIn: true),
      settingsRepository: SettingsRepositoryLocalFake(),
      walletRepository: instantWalletRepository(),
      detectedPaymentRepository: DetectedPaymentRepositoryLocalFake(),
    );
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  group('HomeViewModel', () {
    test('shows the connection mark from sync, unless turned off', () {
      final sync = FakeSyncRepository();
      final settings = SettingsRepositoryLocalFake();
      final viewModel = HomeViewModel(
        transactionRepository: instantTransactionRepository(),
        budgetRepository: instantBudgetRepository(),
        authRepository: instantAuthRepository(signedIn: true),
        settingsRepository: settings,
        walletRepository: instantWalletRepository(),
        detectedPaymentRepository: DetectedPaymentRepositoryLocalFake(),
        syncRepository: sync,
      );
      addTearDown(viewModel.dispose);
      var notified = 0;
      viewModel.addListener(() => notified++);

      expect(viewModel.connection, isNull, reason: 'signed out');
      sync.status = SyncStatus.idle;
      expect(viewModel.connection, ConnectionMark.online);
      sync.status = SyncStatus.offline;
      expect(viewModel.connection, ConnectionMark.offline);
      sync.status = SyncStatus.failed;
      expect(viewModel.connection, ConnectionMark.notSyncing);
      expect(notified, 3);

      settings.setShowConnectionStatus(false);
      expect(viewModel.connection, isNull);
    });

    test('a sync starting and finishing does not rebuild Home', () {
      final sync = FakeSyncRepository()..status = SyncStatus.idle;
      final viewModel = HomeViewModel(
        transactionRepository: instantTransactionRepository(),
        budgetRepository: instantBudgetRepository(),
        authRepository: instantAuthRepository(signedIn: true),
        settingsRepository: SettingsRepositoryLocalFake(),
        walletRepository: instantWalletRepository(),
        detectedPaymentRepository: DetectedPaymentRepositoryLocalFake(),
        syncRepository: sync,
      );
      addTearDown(viewModel.dispose);
      var notified = 0;
      viewModel.addListener(() => notified++);

      sync.status = SyncStatus.syncing;
      sync.status = SyncStatus.idle;
      expect(notified, 0);
      expect(viewModel.connection, ConnectionMark.online);
    });

    test('works the figures out again when a setting changes', () async {
      final settings = SettingsRepositoryLocalFake();
      final viewModel = HomeViewModel(
        transactionRepository: instantTransactionRepository(),
        budgetRepository: instantBudgetRepository(),
        authRepository: instantAuthRepository(signedIn: true),
        settingsRepository: settings,
        walletRepository: instantWalletRepository(),
        detectedPaymentRepository: DetectedPaymentRepositoryLocalFake(),
      );
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();
      expect(viewModel.spending.cycle, viewModel.cycle);

      final before = viewModel.spending.cycle;
      await settings.setPayday(viewModel.payday == 25 ? 1 : 25);
      expect(viewModel.spending.cycle, isNot(before));
      expect(viewModel.spending.cycle, viewModel.cycle);
    });

    test('starts loading as soon as it is created', () {
      final viewModel = buildViewModel();

      expect(viewModel.isLoading, isTrue);
      expect(viewModel.hasData, isFalse);
      expect(viewModel.hasError, isFalse);
    });

    test('loads the monthly summary', () async {
      final viewModel = buildViewModel();

      await viewModel.load.execute();

      expect(viewModel.isLoading, isFalse);
      expect(viewModel.hasData, isTrue);
      expect(viewModel.load.completed, isTrue);
      final summary = viewModel.summary!;
      expect(summary.income, 12500);
      expect(summary.expenses, 7680);
      expect(summary.net, 4820);
    });

    test('loads the top budget alert', () async {
      final viewModel = buildViewModel();

      await viewModel.load.execute();

      final alert = viewModel.budgetAlert!;
      expect(alert.categoryName, 'Groceries');
      expect(alert.percentRounded, 97);
      expect(alert.remaining, 100);
    });

    test('loads the 5 most recent transactions, newest first', () async {
      final viewModel = buildViewModel();

      await viewModel.load.execute();

      final recent = viewModel.recentTransactions;
      expect(recent, hasLength(5));
      expect(recent.map((t) => t.title), [
        'Shoprite',
        'Salary',
        'Fuel',
        'ZESCO units',
        'MTN airtime',
      ]);
      for (var i = 1; i < recent.length; i++) {
        expect(recent[i - 1].date.isAfter(recent[i].date), isTrue);
      }
    });

    test('exposes the error state when a repository fails', () async {
      final viewModel = buildViewModel(
        transactions: FailingTransactionRepository(
          instantTransactionRepository(),
        ),
      );

      await viewModel.load.execute();

      expect(viewModel.hasError, isTrue);
      expect(viewModel.hasData, isFalse);
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.recentTransactions, isEmpty);
    });

    test('recovers on retry after a failure', () async {
      final repository = FailingTransactionRepository(
        instantTransactionRepository(),
      );
      final viewModel = buildViewModel(transactions: repository);
      await viewModel.load.execute();
      expect(viewModel.hasError, isTrue);

      repository.shouldFail = false;
      await viewModel.load.execute();

      expect(viewModel.hasError, isFalse);
      expect(viewModel.hasData, isTrue);
      expect(viewModel.summary!.net, 4820);
    });

    test('keeps existing data when a refresh fails', () async {
      final repository = FailingTransactionRepository(
        instantTransactionRepository(),
        shouldFail: false,
      );
      final viewModel = buildViewModel(transactions: repository);
      await viewModel.load.execute();

      repository.shouldFail = true;
      await viewModel.load.execute();

      expect(viewModel.hasError, isTrue);
      expect(viewModel.hasData, isTrue);
      expect(viewModel.recentTransactions, hasLength(5));
    });

    test('forecasts daily spending to payday from the wallets', () async {
      final settings = SettingsRepositoryLocalFake();
      final viewModel = HomeViewModel(
        transactionRepository: instantTransactionRepository(),
        budgetRepository: instantBudgetRepository(),
        authRepository: instantAuthRepository(signedIn: true),
        settingsRepository: settings,
        walletRepository: instantWalletRepository(),
        detectedPaymentRepository: DetectedPaymentRepositoryLocalFake(),
      );
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      final forecast = viewModel.forecast!;
      expect(forecast.cycle.isCalendarMonth, isTrue);
      expect(
        forecast.safePerDay,
        closeTo(forecast.balance / viewModel.daysToPayday, 0.001),
      );

      var notified = false;
      viewModel.addListener(() => notified = true);
      viewModel.setPayday(25);
      await Future<void>.delayed(Duration.zero);
      expect(notified, isTrue);
      expect(viewModel.payday, 25);
      expect(viewModel.forecast!.cycle.start.day, 25);
    });

    test('toggleHideAmounts flips the flag and notifies', () async {
      final viewModel = buildViewModel();
      await viewModel.load.execute();
      var notified = 0;
      viewModel.addListener(() => notified++);

      viewModel.toggleHideAmounts();
      expect(viewModel.hideAmounts, isTrue);
      viewModel.toggleHideAmounts();
      expect(viewModel.hideAmounts, isFalse);

      expect(notified, 2);
    });

    test('reads the name and initials from the signed-in user', () {
      final viewModel = buildViewModel();

      expect(viewModel.userName, 'Paul Mubanga');
      expect(viewModel.userInitials, 'PM');
    });

    test('updates the name when the profile changes', () async {
      final auth = instantAuthRepository(signedIn: true);
      final viewModel = HomeViewModel(
        transactionRepository: instantTransactionRepository(),
        budgetRepository: instantBudgetRepository(),
        authRepository: auth,
        settingsRepository: SettingsRepositoryLocalFake(),
        walletRepository: instantWalletRepository(),
        detectedPaymentRepository: DetectedPaymentRepositoryLocalFake(),
      );
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();
      var notified = 0;
      viewModel.addListener(() => notified++);

      await auth.updateProfile(name: 'Mwila Banda', phone: '');

      expect(viewModel.userName, 'Mwila Banda');
      expect(viewModel.userInitials, 'MB');
      expect(notified, greaterThan(0));
    });

    test('greets by the time of day', () {
      expect(
        HomeViewModel.greetingFor(DateTime(2026, 1, 1, 5)),
        'Good morning',
      );
      expect(
        HomeViewModel.greetingFor(DateTime(2026, 1, 1, 11, 59)),
        'Good morning',
      );
      expect(
        HomeViewModel.greetingFor(DateTime(2026, 1, 1, 12)),
        'Good afternoon',
      );
      expect(
        HomeViewModel.greetingFor(DateTime(2026, 1, 1, 17)),
        'Good evening',
      );
      expect(
        HomeViewModel.greetingFor(DateTime(2026, 1, 1, 2)),
        'Good evening',
      );
    });

    test('greets by the preferred name, else the first name', () async {
      final auth = instantAuthRepository(signedIn: true);
      final viewModel = HomeViewModel(
        transactionRepository: instantTransactionRepository(),
        budgetRepository: instantBudgetRepository(),
        authRepository: auth,
        settingsRepository: SettingsRepositoryLocalFake(),
        walletRepository: instantWalletRepository(),
        detectedPaymentRepository: DetectedPaymentRepositoryLocalFake(),
      );
      addTearDown(viewModel.dispose);
      expect(viewModel.displayName, 'Paul');

      await auth.updateProfile(
        name: 'Paul Mubanga',
        phone: '',
        preferredName: 'PM',
      );
      expect(viewModel.displayName, 'PM');
    });
  });
}
