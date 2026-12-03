import 'package:flutter_expensetracker/data/repositories/grocery/grocery_repository_local_fake.dart';
import 'package:flutter_expensetracker/data/repositories/transaction/transaction_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/grocery.dart';
import 'package:flutter_expensetracker/domain/models/transaction.dart';
import 'package:flutter_expensetracker/ui/groceries/view_models/grocery_list_view_model.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  final now = DateTime(2026, 11, 29, 10);

  final history = [
    PriceRecord(
      id: 'p1',
      itemName: 'Cooking oil',
      shop: 'Shoprite',
      price: 89,
      quantity: 2,
      unit: 'L',
      date: DateTime(2026, 11, 1),
    ),
    PriceRecord(
      id: 'p2',
      itemName: 'Bread',
      shop: 'Pick n Pay',
      price: 25,
      date: DateTime(2026, 11, 8),
    ),
    PriceRecord(
      id: 'p3',
      itemName: 'bread',
      shop: 'Shoprite',
      price: 26,
      date: DateTime(2026, 11, 15),
    ),
  ];

  /// Lets the reloads changes start finish.
  Future<void> settle() => pumpEventQueue();

  ({
    GroceryListViewModel vm,
    GroceryRepositoryLocalFake groceries,
    TransactionRepositoryLocalFake transactions,
  })
  build() {
    final groceries = GroceryRepositoryLocalFake(records: history);
    final transactions = instantTransactionRepository(now: now);
    final vm = GroceryListViewModel(
      groceryRepository: groceries,
      transactionRepository: transactions,
      categoryRepository: instantCategoryRepository(),
      walletRepository: instantWalletRepository(now: now),
      clock: () => now,
    );
    addTearDown(vm.dispose);
    return (vm: vm, groceries: groceries, transactions: transactions);
  }

  test('adds items, and the same item again adds to its line', () async {
    final (:vm, groceries: _, transactions: _) = build();
    await settle();
    expect(vm.isEmpty, isTrue);

    await vm.add.execute((name: 'Bread', quantity: '', unit: null));
    await vm.add.execute((name: 'Cooking oil', quantity: '2', unit: 'L'));
    await vm.add.execute((name: ' bread ', quantity: '2', unit: null));
    await settle();

    expect(vm.toBuy.map((i) => (i.name, i.quantityLabel)), [
      ('Bread', '× 3'),
      ('Cooking oil', '2 L'),
    ]);
  });

  test('suggests items bought before that are not on the list', () async {
    final (:vm, groceries: _, transactions: _) = build();
    await settle();
    expect(vm.suggestions(''), ['Bread', 'Cooking oil']);
    expect(vm.suggestions('oil'), ['Cooking oil']);

    await vm.add.execute((name: 'BREAD', quantity: '', unit: null));
    await settle();
    expect(vm.suggestions(''), ['Cooking oil']);
    expect(vm.shops, ['Shoprite', 'Pick n Pay']);
    expect(vm.lastPriceFor('Bread')!.price, 26);
  });

  test('ticking off and prices fill the basket', () async {
    final (:vm, groceries: _, transactions: _) = build();
    await settle();
    await vm.add.execute((name: 'Bread', quantity: '', unit: null));
    await vm.add.execute((name: 'Milk', quantity: '', unit: null));
    await settle();

    await vm.toggle(vm.toBuy.first);
    await settle();
    expect(vm.inBasket.single.name, 'Bread');
    await vm.setPrice(vm.inBasket.single, '27.50');
    await settle();
    expect(vm.basketTotal, 27.5);
    expect(vm.pricedCount, 1);

    await vm.setPrice(vm.inBasket.single, '');
    await settle();
    expect(vm.inBasket.single.price, isNull);
  });

  test(
    'finishing records one expense, keeps prices, clears the basket',
    () async {
      final (:vm, :groceries, :transactions) = build();
      await settle();
      await vm.add.execute((name: 'Bread', quantity: '', unit: null));
      await vm.add.execute((name: 'Oil', quantity: '2', unit: 'L'));
      await vm.add.execute((name: 'Rice', quantity: '', unit: null));
      await settle();
      final [bread, oil, _] = vm.toBuy;
      await vm.toggle(bread);
      await vm.toggle(oil);
      await settle();
      await vm.setPrice(vm.inBasket.first, '28');
      await vm.setPrice(vm.inBasket.last, '92');
      await settle();

      await vm.finish.execute((shop: 'Shoprite', walletId: null, total: ''));
      await settle();

      expect(vm.finish.completed, isTrue);
      final trip = vm.takeLastTrip()!;
      expect(trip.total, 120);
      expect(trip.prices, 2);
      final added =
          (await transactions.getTransactions() as Ok<List<Transaction>>).value
              .firstWhere((t) => t.title == 'Shoprite');
      expect(added.amount, 120);
      expect(added.categoryName, 'Groceries');
      expect(added.note, 'Bread, Oil');
      final records =
          (await groceries.getPriceRecords() as Ok<List<PriceRecord>>).value;
      final oilRecord = records.firstWhere((r) => r.itemName == 'Oil');
      expect(oilRecord.unitPrice, 46);
      expect(oilRecord.transactionId, added.id);
      expect(vm.inBasket, isEmpty);
      expect(vm.toBuy.single.name, 'Rice');
    },
  );

  test('a total from the receipt wins over the entered prices', () async {
    final (:vm, groceries: _, :transactions) = build();
    await settle();
    await vm.add.execute((name: 'Bread', quantity: '', unit: null));
    await settle();
    await vm.toggle(vm.toBuy.single);
    await settle();
    expect(vm.validateTotal(''), isNotNull, reason: 'no prices entered');

    await vm.finish.execute((shop: '', walletId: null, total: '350'));
    final added =
        (await transactions.getTransactions() as Ok<List<Transaction>>).value
            .firstWhere((t) => t.title == 'Groceries');
    expect(added.amount, 350);
    expect(vm.takeLastTrip()!.prices, 0);
  });

  group('several lists', () {
    test('a new list is shown and keeps its own items', () async {
      final (:vm, groceries: _, transactions: _) = build();
      await vm.load.execute();
      await vm.add.execute((name: 'Bread', quantity: '', unit: null));
      await settle();

      await vm.saveList.execute((list: null, name: '  Monthly   shop '));
      await settle();
      expect(vm.selectedName, 'Monthly shop');
      expect(vm.isEmpty, isTrue);

      await vm.add.execute((name: 'Rice', quantity: '10', unit: 'kg'));
      await vm.add.execute((name: 'Bread', quantity: '', unit: null));
      await settle();
      expect(vm.toBuy.map((i) => i.name), ['Rice', 'Bread']);
      // Bread on another list doesn't add to the main list's line.
      expect(vm.toBuyCountOn(null), 1);
      expect(vm.toBuyCountOn(vm.selectedListId), 2);

      vm.selectList(null);
      expect(vm.selectedName, ShoppingList.mainName);
      expect(vm.toBuy.map((i) => i.name), ['Bread']);
    });

    test('names must be new and not blank', () async {
      final (:vm, groceries: _, transactions: _) = build();
      await vm.load.execute();
      await vm.saveList.execute((list: null, name: 'Weekly'));
      await settle();

      final results = <Object?>[];
      for (final name in ['', 'weekly', 'Shopping list']) {
        await vm.saveList.execute((list: null, name: name));
        results.add((vm.saveList.result as Error).error);
      }
      expect(results.map((e) => (e as ListException).problem), [
        ListProblem.emptyName,
        ListProblem.duplicateName,
        ListProblem.duplicateName,
      ]);
      expect(vm.lists, hasLength(1));
    });

    test(
      'renaming keeps the list; deleting goes back to the main list',
      () async {
        final (:vm, :groceries, transactions: _) = build();
        await vm.load.execute();
        await vm.saveList.execute((list: null, name: 'Weekly'));
        await settle();
        await vm.add.execute((name: 'Milk', quantity: '', unit: null));
        await settle();

        await vm.saveList.execute((list: vm.selectedList, name: 'Top-up'));
        await settle();
        expect(vm.selectedName, 'Top-up');

        await vm.deleteList.execute(vm.selectedListId!);
        await settle();
        expect(vm.selectedListId, isNull);
        expect(vm.lists, isEmpty);
        final left =
            (await groceries.getItems() as Ok<List<GroceryItem>>).value;
        expect(left, isEmpty);
      },
    );

    test(
      'finishing shopping takes only the basket of the list shown',
      () async {
        final (:vm, :groceries, transactions: _) = build();
        await vm.load.execute();
        await vm.add.execute((name: 'Bread', quantity: '', unit: null));
        await settle();
        await vm.toggle(vm.toBuy.single);
        await settle();

        await vm.saveList.execute((list: null, name: 'Weekly'));
        await settle();
        expect(vm.inBasket, isEmpty);
        await vm.add.execute((name: 'Milk', quantity: '', unit: null));
        await settle();
        await vm.toggle(vm.toBuy.single);
        await settle();

        await vm.finish.execute((shop: 'Spar', walletId: null, total: '40'));
        await settle();
        final left =
            (await groceries.getItems() as Ok<List<GroceryItem>>).value;
        expect(left.map((i) => i.name), ['Bread']);
      },
    );
  });
}
