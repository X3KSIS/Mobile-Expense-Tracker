import 'package:flutter_expensetracker/data/repositories/settings/settings_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/category/default_categories.dart';
import 'package:flutter_expensetracker/data/repositories/transaction/transaction_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/budget.dart';
import 'package:flutter_expensetracker/domain/models/budget_progress.dart';
import 'package:flutter_expensetracker/domain/models/transaction_draft.dart';
import 'package:flutter_expensetracker/ui/budgets/view_models/budgets_view_model.dart';
import 'package:flutter_expensetracker/utils/currency.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  final now = DateTime(2026, 11, 25, 15);

  ({BudgetsViewModel viewModel, TransactionRepositoryLocalFake transactions})
  build({SettingsRepositoryLocalFake? settingsRepository}) {
    final settings = settingsRepository ?? SettingsRepositoryLocalFake();
    final transactions = instantTransactionRepository(now: now);
    final viewModel = BudgetsViewModel(
      budgetRepository: instantBudgetRepository(),
      transactionRepository: transactions,
      categoryRepository: instantCategoryRepository(),
      settingsRepository: settings,
      clock: () => now,
    );
    addTearDown(viewModel.dispose);
    return (viewModel: viewModel, transactions: transactions);
  }

  group('BudgetsViewModel', () {
    test('shows each budget\'s progress, most used first', () async {
      final viewModel = build().viewModel;

      await viewModel.load.execute();

      final names = viewModel.progress.map((p) => p.budget.categoryName);
      expect(names.first, 'Groceries');
      expect(viewModel.progress.first.percentRounded, 97);
      expect(viewModel.totalLimit, 3300 + 1500 + 800 + 300 + 600);
      expect(viewModel.totalSpent, 3200 + 530 + 300 + 150);
      expect(viewModel.overCount, 0);
    });

    test('counts the days left in the month', () {
      final viewModel = build().viewModel;

      // 25 to 30 November inclusive.
      expect(viewModel.daysLeft, 6);
    });

    test('offers only categories without a budget', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();

      final names = viewModel.availableCategories.map((c) => c.name);

      expect(names, contains('Housing'));
      expect(names, isNot(contains('Groceries')));
    });

    test('adds a budget for a new category', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();

      await viewModel.save.execute((
        budget: null,
        name: 'Housing',
        icon: 'housing',
        limit: '4,000',
        rollover: false,
        fixed: false,
      ));
      await viewModel.load.execute();

      final housing = viewModel.progress.firstWhere(
        (p) => p.budget.categoryName == 'Housing',
      );
      expect(housing.budget.limit, 4000);
      expect(housing.spent, 3500);
    });

    test('edits a limit', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();
      final airtime = viewModel.progress
          .firstWhere((p) => p.budget.categoryName == 'Airtime')
          .budget;

      await viewModel.save.execute((
        budget: airtime,
        name: airtime.categoryName,
        icon: airtime.categoryIcon,
        limit: '100',
        rollover: false,
        fixed: false,
      ));
      await viewModel.load.execute();
      final edited = viewModel.progress.firstWhere(
        (p) => p.budget.categoryName == 'Airtime',
      );
      expect(edited.isOverLimit, isTrue);
      expect(viewModel.overCount, 1);
    });

    test('a fixed budget is paid or not, never spread per day', () async {
      final (:viewModel, :transactions) = build();
      await viewModel.load.execute();
      final dayToDay = viewModel.safePerDay;

      await viewModel.save.execute((
        budget: null,
        name: 'Netflix',
        icon: 'entertainment',
        limit: '200',
        // Ignored: a fixed cost has nothing to carry over.
        rollover: true,
        fixed: true,
      ));
      await viewModel.load.execute();
      BudgetProgress netflix() => viewModel.progress.firstWhere(
        (p) => p.budget.categoryName == 'Netflix',
      );

      expect(netflix().isFixed, isTrue);
      expect(netflix().budget.rollsOver, isFalse);
      expect(netflix().paymentStatus, PaymentStatus.notPaid);
      expect(viewModel.fixedToPay, 200);
      // Its 200 isn't added to what can be spent per day.
      expect(viewModel.safePerDay, closeTo(dayToDay, 0.001));

      await viewModel.markPaid.execute(netflix());
      await viewModel.load.execute();

      expect(viewModel.markPaid.completed, isTrue);
      expect(netflix().paymentStatus, PaymentStatus.paid);
      expect(viewModel.fixedToPay, 0);
      final all = (await transactions.getTransactions()) as Ok;
      expect(
        (all.value as List).where((t) => t.categoryName == 'Netflix'),
        hasLength(1),
      );
    });

    test(
      'carrying over starts from this cycle and can be switched off',
      () async {
        final viewModel = build().viewModel;
        await viewModel.load.execute();
        Budget airtime() => viewModel.progress
            .firstWhere((p) => p.budget.categoryName == 'Airtime')
            .budget;

        Future<void> save({required bool rollover}) async {
          final b = airtime();
          await viewModel.save.execute((
            budget: b,
            name: b.categoryName,
            icon: b.categoryIcon,
            limit: formatWhole(b.limit),
            rollover: rollover,
            fixed: false,
          ));
          await viewModel.load.execute();
        }

        await save(rollover: true);
        expect(airtime().rolloverFrom, viewModel.cycle.start);
        // Nothing carried yet: it counts from the cycle it was switched on.
        expect(
          viewModel.progress
              .firstWhere((p) => p.budget.categoryName == 'Airtime')
              .carried,
          0,
        );

        await save(rollover: true);
        expect(airtime().rolloverFrom, viewModel.cycle.start);

        await save(rollover: false);
        expect(airtime().rolloverFrom, isNull);
      },
    );

    test('deletes only budgets with nothing spent this cycle', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();
      final used = viewModel.progress.firstWhere((p) => p.spent > 0);
      final unused = viewModel.progress.firstWhere((p) => p.spent == 0);
      expect(viewModel.canDelete(used), isFalse);
      expect(viewModel.canDelete(unused), isTrue);

      await viewModel.delete.execute(used.budget.id);
      expect(viewModel.delete.error, isTrue);
      expect(
        BudgetsViewModel.messageFor(
          (viewModel.delete.result! as Error<void>).error,
        ),
        contains("can't be deleted"),
      );

      await viewModel.delete.execute(unused.budget.id);
      await viewModel.load.execute();
      final names = viewModel.progress.map((p) => p.budget.categoryName);
      expect(names, contains(used.budget.categoryName));
      expect(names, isNot(contains(unused.budget.categoryName)));
    });

    test(
      'adds a budget with its own name and icon as a new category',
      () async {
        final viewModel = build().viewModel;
        await viewModel.load.execute();

        await viewModel.save.execute((
          budget: null,
          name: 'Pocket money',
          icon: 'pocket_money',
          limit: '500',
          rollover: false,
          fixed: false,
        ));
        await viewModel.load.execute();

        final pocket = viewModel.progress.firstWhere(
          (p) => p.budget.categoryName == 'Pocket money',
        );
        expect(pocket.budget.categoryIcon, 'pocket_money');
        expect(pocket.budget.limit, 500);
        expect(viewModel.categoryNamed('pocket money')?.icon, 'pocket_money');
      },
    );

    test('renames a budget and changes its icon with its category', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();
      final airtime = viewModel.progress
          .firstWhere((p) => p.budget.categoryName == 'Airtime')
          .budget;

      await viewModel.save.execute((
        budget: airtime,
        name: 'Talk time',
        icon: 'phone',
        limit: '300',
        rollover: false,
        fixed: false,
      ));
      await viewModel.load.execute();

      final renamed = viewModel.progress.firstWhere(
        (p) => p.budget.id == airtime.id,
      );
      expect(renamed.budget.categoryName, 'Talk time');
      expect(renamed.budget.categoryIcon, 'phone');
      expect(viewModel.categoryNamed('Talk time')?.icon, 'phone');
      expect(viewModel.categoryNamed('Airtime'), isNull);
    });

    test('refuses a second budget with the same name', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();

      await viewModel.save.execute((
        budget: null,
        name: 'groceries',
        icon: 'groceries',
        limit: '100',
        rollover: false,
        fixed: false,
      ));

      expect(viewModel.save.error, isTrue);
      expect(
        BudgetsViewModel.messageFor(
          (viewModel.save.result! as Error<void>).error,
        ),
        'You already have a budget with that name.',
      );
    });

    test('new expenses move the progress', () async {
      final built = build();
      final viewModel = built.viewModel;
      await viewModel.load.execute();

      await built.transactions.addTransaction(
        TransactionDraft(
          title: 'Spar',
          amount: 300,
          category: DefaultCategories.groceries,
          date: now,
        ),
      );
      await viewModel.load.execute();

      final groceries = viewModel.progress.first;
      expect(groceries.spent, 3500);
      expect(groceries.isOverLimit, isTrue);
    });

    test('gives each budget a status', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();

      BudgetStatus statusOf(String name) => viewModel.progress
          .firstWhere((p) => p.budget.categoryName == name)
          .status;
      expect(statusOf('Groceries'), BudgetStatus.nearLimit);
      expect(statusOf('Transport'), BudgetStatus.onTrack);
      expect(statusOf('Eating out'), BudgetStatus.notStarted);
    });

    test('works out the daily allowance and average', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();

      final groceries = viewModel.progress.first;
      // ZMW 100 left over the 6 days from 25 to 30 November.
      expect(viewModel.dailyAllowance(groceries), closeTo(100 / 6, 0.001));
      // ZMW 3,200 over the first 25 days.
      expect(viewModel.dailyAverage(groceries), 128);
    });

    test('reorders budgets straight away and keeps the order', () async {
      final viewModel = build().viewModel;
      await viewModel.load.execute();
      List<String> names() =>
          viewModel.progress.map((p) => p.budget.categoryName).toList();
      final before = names();

      final saving = viewModel.reorder.execute((0, 2));
      expect(names(), [before[1], before[2], before[0], ...before.skip(3)]);
      await saving;
      await viewModel.load.execute();

      expect(names(), [before[1], before[2], before[0], ...before.skip(3)]);
    });

    test('measures budgets over the pay cycle', () async {
      final settings = SettingsRepositoryLocalFake(payday: 25);
      final viewModel = build(settingsRepository: settings).viewModel;
      await viewModel.load.execute();

      // 25 Nov to 24 Dec: only this cycle's spending counts.
      expect(viewModel.cycle.start, DateTime(2026, 11, 25));
      expect(viewModel.daysLeft, 30);
      final groceries = viewModel.progress.firstWhere(
        (p) => p.budget.categoryName == 'Groceries',
      );
      expect(groceries.spent, lessThan(3200));
    });

    test('validates the limit', () {
      final viewModel = build().viewModel;

      expect(viewModel.validateLimit(''), 'Enter a monthly limit');
      expect(viewModel.validateLimit('0'), 'The limit must be more than zero');
      expect(viewModel.validateLimit('1,500'), isNull);
    });

    test('pace, per-day allowance and suggestions', () async {
      final (:viewModel, transactions: _) = build();
      await viewModel.load.execute();

      expect(viewModel.cycleFraction, closeTo(25 / 30, 0.001));
      final groceries = viewModel.progress.firstWhere(
        (p) => p.budget.categoryName == 'Groceries',
      );
      expect(
        viewModel.plannedByToday(groceries),
        closeTo(3300 * 25 / 30, 0.01),
      );
      expect(
        viewModel.safePerDay,
        closeTo(viewModel.totalRemaining / viewModel.daysLeft, 0.001),
      );
      expect(viewModel.attentionCount, greaterThanOrEqualTo(1));

      final suggestions = viewModel.suggestions();
      expect(suggestions.first.category.name, 'Housing');
      expect(suggestions.first.spent, 3500);
      expect(viewModel.unbudgetedSpent, greaterThanOrEqualTo(3500));
      expect(
        suggestions.map((s) => s.category.name),
        isNot(contains('Groceries')),
      );
    });

    test('suggested limits round up to tidy amounts', () {
      expect(BudgetsViewModel.roundUpLimit(430), 450);
      expect(BudgetsViewModel.roundUpLimit(450), 450);
      expect(BudgetsViewModel.roundUpLimit(3420), 3500);
    });
  });
}
