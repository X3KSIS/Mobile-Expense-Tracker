import 'package:flutter/material.dart';
import 'package:flutter_expensetracker/data/repositories/app_lock/app_lock_repository.dart';
import 'package:flutter_expensetracker/data/repositories/app_lock/app_lock_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/debt/debt_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/settings/settings_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/debt.dart';
import 'package:flutter_expensetracker/ui/core/themes/theme.dart';
import 'package:flutter_expensetracker/ui/debts/view_models/debts_view_model.dart';
import 'package:flutter_expensetracker/ui/debts/widgets/debts_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 3, 10);

  late DebtRepositoryLocalFake debts;
  late SettingsRepositoryLocalFake settings;
  late AppLockRepositoryLocalFake lock;

  setUp(() {
    debts = DebtRepositoryLocalFake(
      debts: [
        Debt(
          id: 'd1',
          person: 'Chanda',
          direction: DebtDirection.iOwe,
          amount: 1000,
          startedAt: DateTime(2026, 11, 1),
          dueDate: DateTime(2026, 12, 1),
        ),
        Debt(
          id: 'd2',
          person: 'Mwila',
          direction: DebtDirection.owedToMe,
          amount: 400,
          startedAt: DateTime(2026, 11, 10),
        ),
      ],
      payments: [
        DebtPayment(
          id: 'p1',
          debtId: 'd1',
          amount: 250,
          date: DateTime(2026, 11, 15),
        ),
      ],
    );
    settings = SettingsRepositoryLocalFake();
    lock = AppLockRepositoryLocalFake();
  });

  DebtsViewModel build() {
    final vm = DebtsViewModel(
      debtRepository: debts,
      settingsRepository: settings,
      appLockRepository: lock,
      clock: () => now,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  group('DebtsViewModel', () {
    test('totals what is owed each way and counts overdue debts', () async {
      final vm = build();
      await pumpEventQueue();

      expect(vm.totalOwing, 750);
      expect(vm.totalOwed, 400);
      expect(vm.overdueCount, 1);
      expect(vm.owing.single.debt.person, 'Chanda');
      expect(vm.owed.single.debt.person, 'Mwila');
      expect(vm.settled, isEmpty);
    });

    test('stays locked until the fingerprint or PIN opens it', () async {
      final vm = build();
      expect(vm.isUnlocked, isFalse);

      lock.problem = AppLockProblem.cancelled;
      await vm.unlock.execute();
      expect(vm.isUnlocked, isFalse);

      lock.problem = null;
      await vm.unlock.execute();
      expect(vm.isUnlocked, isTrue);

      vm.lock();
      expect(vm.isUnlocked, isFalse);
    });

    test('adds, pays off, settles and reopens debts', () async {
      final vm = build();
      await pumpEventQueue();

      await vm.save.execute((
        debt: null,
        direction: DebtDirection.owedToMe,
        person: 'Bwalya',
        amount: '1,200',
        startedAt: now,
        dueDate: null,
        note: '  ',
      ));
      await pumpEventQueue();
      final added = vm.owed.firstWhere((s) => s.debt.person == 'Bwalya');
      expect(added.debt.amount, 1200);
      expect(added.debt.note, isNull);
      expect(vm.totalOwed, 1600);

      // Mwila pays back in full: settled.
      await vm.pay.execute((
        debtId: 'd2',
        amount: '400',
        date: now,
        note: 'MoMo',
      ));
      await pumpEventQueue();
      expect(vm.settled.single.debt.id, 'd2');
      expect(vm.settled.single.isPaidOff, isTrue);

      // The rest of Chanda's is forgiven, then reopened.
      await vm.settle.execute('d1');
      await pumpEventQueue();
      expect(vm.totalOwing, 0);
      expect(vm.standingOf('d1')!.isSettled, isTrue);
      await vm.reopen.execute('d1');
      await pumpEventQueue();
      expect(vm.totalOwing, 750);

      // A payment recorded by mistake comes off again.
      await vm.deletePayment.execute('p1');
      await pumpEventQueue();
      expect(vm.totalOwing, 1000);

      await vm.delete.execute('d1');
      await pumpEventQueue();
      expect(vm.standingOf('d1'), isNull);
    });

    test('checks the form', () {
      final vm = build();
      expect(vm.validatePerson(' '), isNotNull);
      expect(vm.validatePerson('Mum'), isNull);
      expect(vm.validateAmount('0'), isNotNull);
      expect(vm.validateAmount('abc'), isNotNull);
      expect(vm.validateAmount('50'), isNull);
    });
  });

  group('DebtsScreen', () {
    Future<void> pump(WidgetTester tester, DebtsViewModel vm) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: DebtsScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('says it is off until switched on', (tester) async {
      await pump(tester, build());

      expect(find.text('Debt tracking is off'), findsOneWidget);
      expect(lock.prompts, 0);
      expect(find.text('Chanda'), findsNothing);
    });

    testWidgets('asks for the lock, then shows who owes what', (tester) async {
      await settings.setDebtsEnabled(true);
      lock.problem = AppLockProblem.cancelled;
      final vm = build();
      await pump(tester, vm);

      expect(lock.prompts, 1);
      expect(find.text('Debts are locked'), findsOneWidget);
      expect(find.text('Chanda'), findsNothing);

      lock.problem = null;
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      expect(find.text('Chanda'), findsOneWidget);
      expect(find.text('Mwila'), findsOneWidget);
      expect(find.text('Overdue by 2 days'), findsOneWidget);

      await tester.tap(find.text('Chanda'));
      await tester.pumpAndSettle();
      expect(find.text('Record a payment'), findsOneWidget);

      await tester.tap(find.text('Record a payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record payment'));
      await tester.pumpAndSettle();

      expect(vm.standingOf('d1')!.isPaidOff, isTrue);
      expect(find.text('Payment recorded'), findsOneWidget);
    });
  });
}
