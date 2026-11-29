import 'package:flutter_expensetracker/data/repositories/category/default_categories.dart';
import 'package:flutter_expensetracker/data/repositories/receipt/receipt_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/transaction/transaction_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/receipt_scan.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_expensetracker/domain/models/transaction_draft.dart';
import 'package:flutter_expensetracker/ui/add_transaction/view_models/add_transaction_view_model.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  final now = DateTime(2026, 11, 25, 15, 30);

  ({
    AddTransactionViewModel vm,
    ReceiptRepositoryLocalFake receipts,
    TransactionRepositoryLocalFake transactions,
  })
  build({
    TransactionType type = TransactionType.expense,
    bool withReceipts = true,
  }) {
    final receipts = ReceiptRepositoryLocalFake();
    final transactions = instantTransactionRepository(now: now);
    final vm = AddTransactionViewModel(
      transactionRepository: transactions,
      categoryRepository: instantCategoryRepository(),
      walletRepository: instantWalletRepository(now: now),
      receiptRepository: withReceipts ? receipts : null,
      initialType: type,
      clock: () => now,
    );
    addTearDown(vm.dispose);
    return (vm: vm, receipts: receipts, transactions: transactions);
  }

  test('offers scanning for new transactions only', () async {
    expect(build().vm.canScanReceipts, isTrue);
    expect(build(withReceipts: false).vm.canScanReceipts, isFalse);
  });

  test('fills amount, shop, date and the shop\'s category', () async {
    final (:vm, :receipts, transactions: _) = build();
    await vm.loadCategories.execute();
    receipts.next = ReceiptScan(
      total: 245.5,
      shop: 'Shoprite',
      date: DateTime(2026, 11, 24, 18, 5),
      categoryHint: 'Groceries',
    );

    await vm.scanReceipt.execute('/photos/receipt.jpg');

    expect(receipts.scanned, ['/photos/receipt.jpg']);
    final prefill = (vm.scanReceipt.result! as Ok<ReceiptPrefill?>).value!;
    expect(prefill.amount, '245.50');
    expect(prefill.title, 'Shoprite');
    expect(vm.date, DateTime(2026, 11, 24, 18, 5));
    expect(vm.selectedCategory?.name, 'Groceries');
    expect(vm.offersQuickPicks, isFalse);
    expect(vm.receiptNote, 'Read from your receipt. Check it matches.');
  });

  test('switches an income form to an expense', () async {
    final (:vm, :receipts, transactions: _) = build(
      type: TransactionType.income,
    );
    await vm.loadCategories.execute();
    receipts.next = const ReceiptScan(total: 80);

    await vm.scanReceipt.execute('a.jpg');

    expect(vm.isExpense, isTrue);
    expect(vm.selectedCategory?.type, TransactionType.expense);
  });

  test('prefers the category last used at that shop', () async {
    final (:vm, :receipts, :transactions) = build();
    await transactions.addTransaction(
      TransactionDraft(
        title: 'Corner Shop',
        amount: 30,
        category: DefaultCategories.eatingOut,
        date: now.subtract(const Duration(days: 3)),
      ),
    );
    await vm.loadCategories.execute();
    receipts.next = const ReceiptScan(
      total: 55,
      shop: 'corner shop',
      categoryHint: 'Groceries',
    );

    await vm.scanReceipt.execute('a.jpg');

    expect(vm.selectedCategory?.name, 'Eating out');
  });

  test('leaves what was not found and says so', () async {
    final (:vm, :receipts, transactions: _) = build();
    await vm.loadCategories.execute();
    final before = vm.date;
    receipts.next = const ReceiptScan(shop: 'Hardware World');

    await vm.scanReceipt.execute('a.jpg');

    final prefill = (vm.scanReceipt.result! as Ok<ReceiptPrefill?>).value!;
    expect(prefill.amount, isNull);
    expect(prefill.title, 'Hardware World');
    expect(vm.date, before);
    expect(vm.receiptNote, contains("couldn't find the total or the date"));

    vm.dismissReceiptNote();
    expect(vm.receiptNote, isNull);
  });

  test('completes with null when nothing could be read', () async {
    final (:vm, :receipts, transactions: _) = build();
    await vm.loadCategories.execute();
    receipts.next = const ReceiptScan();

    await vm.scanReceipt.execute('a.jpg');

    expect(vm.scanReceipt.completed, isTrue);
    expect((vm.scanReceipt.result! as Ok<ReceiptPrefill?>).value, isNull);
    expect(vm.receiptNote, isNull);
  });

  test('reports an unreadable photo as an error', () async {
    final (:vm, :receipts, transactions: _) = build();
    await vm.loadCategories.execute();
    receipts.fail = true;

    await vm.scanReceipt.execute('a.jpg');

    expect(vm.scanReceipt.error, isTrue);
  });
}
