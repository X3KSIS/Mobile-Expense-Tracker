import 'package:flutter/material.dart';
import 'package:flutter_expensetracker/data/repositories/grocery/grocery_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/grocery.dart';
import 'package:flutter_expensetracker/ui/core/themes/theme.dart';
import 'package:flutter_expensetracker/ui/groceries/view_models/grocery_list_view_model.dart';
import 'package:flutter_expensetracker/ui/groceries/widgets/grocery_list_screen.dart';
import 'package:flutter_expensetracker/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../testing/fakes/fake_repositories.dart';

void main() {
  final now = DateTime(2026, 11, 29, 10);

  testWidgets('add, tick off with a price, and finish shopping', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final groceries = GroceryRepositoryLocalFake();
    final vm = GroceryListViewModel(
      groceryRepository: groceries,
      transactionRepository: instantTransactionRepository(now: now),
      categoryRepository: instantCategoryRepository(),
      walletRepository: instantWalletRepository(now: now),
      clock: () => now,
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: GroceryListScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Shopping list is empty'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Bread');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to the list'));
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('Finish shopping'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Put Bread in the basket'));
    await tester.pumpAndSettle();
    expect(find.text('IN THE BASKET · 1'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Price'), '28');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('1 in the basket · ZMW 28.00 so far'), findsOneWidget);

    await tester.tap(find.text('Finish shopping'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. Shoprite'),
      'Shoprite',
    );
    await tester.tap(find.text('Record shopping'));
    await tester.pumpAndSettle();

    expect(
      find.text('Recorded ZMW 28.00 at Shoprite. 1 price saved.'),
      findsOneWidget,
    );
    expect(find.text('Shopping list is empty'), findsOneWidget);
    final records =
        (await groceries.getPriceRecords() as Ok<List<PriceRecord>>).value;
    expect(records.single.shop, 'Shoprite');
    semantics.dispose();
  });

  testWidgets('a new list is made, shown and deleted', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final groceries = GroceryRepositoryLocalFake(
      items: [GroceryItem(id: 'i1', name: 'Bread', addedAt: now)],
    );
    final vm = GroceryListViewModel(
      groceryRepository: groceries,
      transactionRepository: instantTransactionRepository(now: now),
      categoryRepository: instantCategoryRepository(),
      walletRepository: instantWalletRepository(now: now),
      clock: () => now,
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: GroceryListScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsOneWidget);

    await tester.tap(find.text('New list'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. Monthly shop'),
      'Monthly shop',
    );
    await tester.tap(find.text('Add list'));
    await tester.pumpAndSettle();
    expect(find.text('List added'), findsOneWidget);
    expect(find.text('Monthly shop is empty'), findsOneWidget);
    expect(find.text('Bread'), findsNothing);

    await tester.tap(find.text('Rename or delete this list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete list'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('List deleted'), findsOneWidget);
    expect(find.text('Monthly shop'), findsNothing);
    expect(find.text('Bread'), findsOneWidget);
  });
}
