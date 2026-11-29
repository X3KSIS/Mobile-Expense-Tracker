import 'package:flutter_expensetracker/data/repositories/bill/bill_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/bill.dart';
import 'package:flutter_expensetracker/domain/models/recurring_payment.dart';
import 'package:flutter_expensetracker/ui/recurring/view_models/recurring_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  final now = DateTime(2026, 11, 25, 15);

  RecurringViewModel build() {
    final vm = RecurringViewModel(
      transactionRepository: instantTransactionRepository(now: now),
      clock: () => now,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  test('splits repeat payments by kind and adds up the month', () async {
    final vm = build();
    await vm.load.execute();

    expect(vm.payments, isNotEmpty);
    expect(
      vm.ofKind(RecurringKind.subscription).map((p) => p.title),
      containsAll(['DStv Compact', 'MTN airtime']),
    );
    expect(
      vm.monthlyTotal,
      closeTo(
        RecurringKind.values.fold<double>(
          0,
          (sum, k) => sum + vm.monthlyTotalOf(k),
        ),
        0.001,
      ),
    );
  });

  test('lists what is due soon or late, soonest first', () async {
    final vm = build();
    await vm.load.execute();

    final due = vm.dueSoon;
    expect(due.map((p) => p.title), contains('DStv Compact'));
    for (var i = 1; i < due.length; i++) {
      expect(due[i - 1].nextDue.isAfter(due[i].nextDue), isFalse);
    }
  });

  test('bills count once, as bills, and add to the month', () async {
    final dstv = Bill(
      id: 'dstv',
      name: 'DStv',
      amount: 500,
      categoryName: 'Entertainment',
      categoryIcon: 'other',
      categoryColor: 0,
      walletId: 'w-cash',
      cadence: BillCadence.monthly,
      nextDue: DateTime(2026, 12, 3),
      anchorDay: 3,
    );
    final school = dstv.copyWith(
      id: 'school',
      name: 'School fees',
      amount: 2400,
      cadence: BillCadence.yearly,
    );
    final without = build();
    await without.load.execute();
    final bills = BillRepositoryLocalFake(bills: [dstv, school]);
    final vm = RecurringViewModel(
      transactionRepository: instantTransactionRepository(now: now),
      billRepository: bills,
      clock: () => now,
    );
    addTearDown(vm.dispose);
    await vm.load.execute();

    expect(vm.bills, hasLength(2));
    expect(vm.billsMonthlyTotal, 700);
    final titles = vm.payments.map((p) => p.title);
    expect(titles, isNot(contains('DStv Compact')));
    expect(vm.payments.length, without.payments.length - 1);
    expect(vm.count, without.payments.length + 1);
    final dstvFound = without.payments.firstWhere(
      (p) => p.title == 'DStv Compact',
    );
    expect(
      vm.monthlyTotal,
      closeTo(without.monthlyTotal - dstvFound.monthlyCost + 700, 0.001),
    );

    // Deleting a bill brings the payment back.
    await bills.deleteBill('dstv');
    await vm.load.execute();
    expect(vm.payments.map((p) => p.title), contains('DStv Compact'));
  });
}
