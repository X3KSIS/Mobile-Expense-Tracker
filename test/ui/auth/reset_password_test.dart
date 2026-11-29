import 'package:flutter/material.dart';
import 'package:flutter_expensetracker/data/repositories/auth/auth_repository_local_fake.dart';
import 'package:flutter_expensetracker/ui/auth/view_models/reset_password_view_model.dart';
import 'package:flutter_expensetracker/ui/auth/widgets/reset_password_screen.dart';
import 'package:flutter_expensetracker/ui/core/themes/theme.dart';
import 'package:flutter_expensetracker/ui/core/ui/labeled_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const email = AuthRepositoryLocalFake.demoEmail;

  ({ResetPasswordViewModel vm, AuthRepositoryLocalFake auth}) build() {
    final auth = AuthRepositoryLocalFake(delay: Duration.zero);
    final vm = ResetPasswordViewModel(
      authRepository: auth,
      email: email,
      resendWait: Duration.zero,
    );
    addTearDown(vm.dispose);
    return (vm: vm, auth: auth);
  }

  test('a wrong code is refused and says so', () async {
    final (:vm, :auth) = build();
    await vm.reset.execute((code: '000000', password: 'newpass123'));
    expect(vm.reset.error, isTrue);
    expect(vm.errorMessage, isNotNull);
    expect(auth.isAuthenticated, isFalse);
  });

  test('the right code sets the password and signs in', () async {
    final (:vm, :auth) = build();
    await vm.reset.execute((
      code: AuthRepositoryLocalFake.validCode,
      password: 'newpass123',
    ));
    expect(vm.reset.completed, isTrue);
    expect(auth.isAuthenticated, isTrue);
    expect(auth.currentPassword, 'newpass123');
  });

  testWidgets('the form checks the code and that passwords match', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final (:vm, :auth) = build();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ResetPasswordScreen(viewModel: vm),
      ),
    );
    Finder field(String label) => find.descendant(
      of: find.widgetWithText(LabeledTextField, label),
      matching: find.byType(TextFormField),
    );

    expect(find.textContaining(email), findsOneWidget);
    await tester.enterText(field('Code'), '123');
    await tester.enterText(field('New password'), 'newpass123');
    await tester.enterText(field('Confirm new password'), 'other123');
    await tester.tap(find.text('Set new password'));
    await tester.pumpAndSettle();
    expect(auth.isAuthenticated, isFalse);

    await tester.enterText(field('Code'), AuthRepositoryLocalFake.validCode);
    await tester.enterText(field('Confirm new password'), 'newpass123');
    await tester.tap(find.text('Set new password'));
    await tester.pumpAndSettle();
    expect(auth.isAuthenticated, isTrue);
  });
}
