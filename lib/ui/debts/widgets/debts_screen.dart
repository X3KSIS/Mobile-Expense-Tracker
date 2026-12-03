import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/debt.dart';
import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/motion.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/empty_state.dart';
import '../../core/ui/expandable_section.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/header_icon_button.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/lock_gate_card.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/skeleton.dart';
import '../view_models/debts_view_model.dart';
import 'debt_details_sheet.dart';
import 'debt_row.dart';
import 'debt_sheet.dart';
import 'debt_summary_card.dart';

/// Money the user owes and is owed, behind the phone's fingerprint or
/// screen lock. Locks again whenever the app leaves the screen.
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key, required this.viewModel});

  final DebtsViewModel viewModel;

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> with WidgetsBindingObserver {
  /// The fingerprint prompt opens by itself once, when the page opens.
  bool _askedOnOpen = false;
  bool _showSettled = false;

  DebtsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vm.addListener(_askOnOpen);
    _askOnOpen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vm.removeListener(_askOnOpen);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _vm.lock();
    }
  }

  void _askOnOpen() {
    if (_askedOnOpen || !_vm.isEnabled || _vm.isUnlocked) return;
    _askedOnOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _vm.unlock.execute();
    });
  }

  void _add() => showDebtSheet(context, viewModel: _vm);

  void _open(DebtStanding s) =>
      showDebtDetailsSheet(context, viewModel: _vm, debtId: s.debt.id);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_vm, _vm.load, _vm.unlock]),
          builder: (context, _) {
            final open = _vm.isEnabled && _vm.isUnlocked;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                Dimens.screenPadding,
                Dimens.gapL,
                Dimens.screenPadding,
                Dimens.screenPadding,
              ),
              children: [
                ScreenHeader(
                  title: 'Debts',
                  trailing: AnimatedOpacity(
                    opacity: open ? 1 : 0,
                    duration: AppMotion.medium,
                    child: IgnorePointer(
                      ignoring: !open,
                      child: HeaderIconButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Add a debt',
                        onPressed: _add,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Dimens.sectionGap),
                FadeSwitcher(child: _body(context)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (!_vm.isEnabled) {
      return EmptyState(
        key: const ValueKey('off'),
        icon: Icons.handshake_outlined,
        title: 'Debt tracking is off',
        message:
            'Turn it on in Preferences to keep track of money you owe and '
            'are owed.',
        actionLabel: 'Open Preferences',
        onAction: () => context.push(Routes.preferences),
      );
    }
    if (!_vm.isUnlocked) {
      return LockGateCard(
        key: const ValueKey('locked'),
        title: 'Debts are locked',
        message: 'Use your fingerprint or phone PIN to see who owes what.',
        loading: _vm.unlock.running,
        error: switch (_vm.unlock.result) {
          Error(:final error) => DebtsViewModel.unlockMessageFor(error),
          _ => null,
        },
        onUnlock: _vm.unlock.execute,
      );
    }
    if (_vm.isLoading) {
      return const Shimmer(
        key: ValueKey('loading'),
        child: SkeletonListCard(rows: 3),
      );
    }
    if (_vm.hasError) {
      return EmptyState(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your debts",
        message: 'Please try again.',
        actionLabel: 'Try again',
        onAction: _vm.load.execute,
      );
    }
    if (_vm.isEmpty) {
      return EmptyState(
        key: const ValueKey('empty'),
        icon: Icons.handshake_outlined,
        title: 'No debts yet',
        message:
            'Add money you borrowed or lent, then record each payment to '
            'see what is left.',
        actionLabel: 'Add a debt',
        onAction: _add,
      );
    }
    return _DebtList(
      key: const ValueKey('list'),
      viewModel: _vm,
      showSettled: _showSettled,
      onToggleSettled: () => setState(() => _showSettled = !_showSettled),
      onOpen: _open,
    );
  }
}

class _DebtList extends StatelessWidget {
  const _DebtList({
    super.key,
    required this.viewModel,
    required this.showSettled,
    required this.onToggleSettled,
    required this.onOpen,
  });

  final DebtsViewModel viewModel;
  final bool showSettled;
  final VoidCallback onToggleSettled;
  final ValueChanged<DebtStanding> onOpen;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final now = vm.now;
    final settled = vm.settled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DebtSummaryCard(
          owing: vm.totalOwing,
          owed: vm.totalOwed,
          overdue: vm.overdueCount,
        ),
        for (final (title, list, total) in [
          ('You owe', vm.owing, vm.totalOwing),
          ('Owed to you', vm.owed, vm.totalOwed),
        ])
          if (list.isNotEmpty) ...[
            const SizedBox(height: Dimens.sectionGap + Dimens.gapS),
            _Heading(title: title, detail: formatZmw(total)),
            ListCard(
              children: [
                for (final s in list)
                  DebtRow(
                    key: ValueKey(s.debt.id),
                    standing: s,
                    now: now,
                    onTap: () => onOpen(s),
                  ),
              ],
            ),
          ],
        if (vm.owing.isEmpty && vm.owed.isEmpty) ...[
          const SizedBox(height: Dimens.sectionGap),
          Text(
            'Everything is settled. Add a new debt with +.',
            style: context.text.body.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        ],
        if (settled.isNotEmpty) ...[
          const SizedBox(height: Dimens.sectionGap),
          _SettledToggle(
            count: settled.length,
            open: showSettled,
            onTap: onToggleSettled,
          ),
          ExpandableSection(
            expanded: showSettled,
            child: Padding(
              padding: const EdgeInsets.only(top: Dimens.gapS),
              child: ListCard(
                children: [
                  for (final s in settled)
                    SettledDebtRow(
                      key: ValueKey(s.debt.id),
                      standing: s,
                      onTap: () => onOpen(s),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Dimens.gapM),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.text.sectionTitle),
            ),
          ),
          Text(detail, style: context.text.caption),
        ],
      ),
    );
  }
}

class _SettledToggle extends StatelessWidget {
  const _SettledToggle({
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Dimens.radiusInput),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Dimens.minTouchTarget),
        child: Row(
          children: [
            Expanded(
              child: Text('Settled ($count)', style: context.text.sectionTitle),
            ),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: AppMotion.expand,
              curve: AppMotion.expandCurve,
              child: Icon(
                Icons.expand_more_rounded,
                color: context.colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
