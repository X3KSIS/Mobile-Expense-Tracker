import 'package:flutter/material.dart';
import 'package:flutter_expensetracker/data/repositories/permission/permission_repository_local_fake.dart';
import 'package:flutter_expensetracker/domain/models/phone_permission.dart';
import 'package:flutter_expensetracker/ui/core/themes/theme.dart';
import 'package:flutter_expensetracker/ui/permissions/view_models/permissions_view_model.dart';
import 'package:flutter_expensetracker/ui/permissions/widgets/permissions_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PermissionsViewModel build(PermissionRepositoryLocalFake repo) {
    final vm = PermissionsViewModel(permissionRepository: repo);
    addTearDown(vm.dispose);
    return vm;
  }

  test('status lists what is missing, in order', () {
    const status = PermissionStatus({PhonePermission.notifications});
    expect(status.missing, [
      PhonePermission.paymentMessages,
      PhonePermission.background,
    ]);
    expect(PermissionStatus.all.missing, isEmpty);
  });

  test('asks for each permission and follows changes', () async {
    final repo = PermissionRepositoryLocalFake(
      refused: {PhonePermission.background},
    );
    final vm = build(repo);
    expect(vm.missingCount, 3);
    expect(vm.next, PhonePermission.paymentMessages);

    await vm.request.execute(PhonePermission.paymentMessages);
    await vm.request.execute(PhonePermission.notifications);
    await vm.request.execute(PhonePermission.background);
    expect(vm.missingCount, 1);
    expect(vm.next, PhonePermission.background);

    // Turned on later in the phone's settings.
    repo.set(PhonePermission.background, allowed: true);
    expect(vm.allAllowed, isTrue);
  });

  testWidgets('the page shows each one and allows them', (tester) async {
    final repo = PermissionRepositoryLocalFake(
      allowed: {PhonePermission.notifications},
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PermissionsScreen(viewModel: build(repo)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Read payment messages'), findsOneWidget);
    expect(find.text('Allowed'), findsOneWidget);
    expect(find.text('Not allowed'), findsNWidgets(2));

    await tester.scrollUntilVisible(
      find.text('Allow the next one'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow the next one'));
    await tester.pumpAndSettle();
    expect(repo.requests[PhonePermission.paymentMessages], 1);

    await tester.scrollUntilVisible(
      find.text('Allow it'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow it'));
    await tester.pumpAndSettle();
    expect(find.text('Everything is allowed'), findsOneWidget);
    expect(find.text('Not allowed'), findsNothing);
  });
}
