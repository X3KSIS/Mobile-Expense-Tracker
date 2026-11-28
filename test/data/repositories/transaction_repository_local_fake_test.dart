import 'package:flutter_expensetracker/data/repositories/transaction/transaction_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Just after midnight once failed: one of today's entries moved and
  // the other didn't, so they swapped order.
  for (final time in [
    DateTime(2026, 11, 29, 0, 30),
    DateTime(2026, 11, 29, 1, 30),
    DateTime(2026, 11, 29, 2, 59),
    DateTime(2026, 11, 29, 15),
  ]) {
    test('today\'s sample entries keep their order at $time', () async {
      final repo = TransactionRepositoryLocalFake(
        now: time,
        delay: Duration.zero,
      );
      final recent = (await repo.getRecentTransactions(
        limit: 2,
      ) as Ok<List<Transaction>>).value;
      expect([for (final t in recent) t.title], ['Shoprite', 'Salary']);
      expect(recent.every((t) => t.date.day == 29), isTrue);
    });
  }
}
