import 'package:flutter/material.dart';

import '../view_models/security_view_model.dart';
import 'password_confirm_sheet.dart';
import 'profile_menu.dart';

/// Clear history and Delete account. Each says what will be lost and asks
/// for the password before going ahead.
class DangerZone extends StatelessWidget {
  const DangerZone({super.key, required this.viewModel});

  final SecurityViewModel viewModel;

  Future<void> _clearHistory(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await showPasswordConfirmSheet(
      context,
      title: 'Clear history',
      message:
          'This deletes every transaction and every transfer between '
          'wallets, on all your devices. Wallet balances go back to their '
          'starting amounts. Your wallets, categories, budgets, bills and '
          'settings stay. This can\'t be undone.',
      actionLabel: 'Clear history',
      command: viewModel.clearHistory,
      errorMessage: () => viewModel.clearHistoryError,
    );
    if (!done) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('History cleared')));
  }

  Future<void> _deleteAccount(BuildContext context) => showPasswordConfirmSheet(
    context,
    title: 'Delete account',
    message:
        'This deletes your account and everything in it: transactions, '
        'wallets, budgets, bills, lists and your profile, on all your '
        'devices. Export your data first if you want a copy. This can\'t '
        'be undone.',
    actionLabel: 'Delete my account',
    command: viewModel.deleteAccount,
    errorMessage: () => viewModel.deleteAccountError,
  );

  @override
  Widget build(BuildContext context) {
    return ProfileMenuSection(
      title: 'Danger zone',
      items: [
        ProfileMenuItem(
          icon: Icons.delete_sweep_outlined,
          title: 'Clear history',
          subtitle: 'Delete all transactions and transfers',
          onTap: () => _clearHistory(context),
        ),
        ProfileMenuItem(
          icon: Icons.person_remove_outlined,
          title: 'Delete account',
          subtitle: 'Your account and all its data',
          onTap: () => _deleteAccount(context),
        ),
      ],
    );
  }
}
