import 'package:flutter/material.dart';

import '../../../domain/models/wallet.dart';
import '../../../utils/currency.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/wallet_tile.dart';
import '../view_models/wallets_view_model.dart';
import 'wallet_sheet.dart';

/// Opens the sheet for moving money between two wallets, optionally
/// filled in from [prefill] (e.g. a cash withdrawal message). Resolves to
/// whether money was moved.
Future<bool> showTransferSheet(
  BuildContext context, {
  required WalletsViewModel viewModel,
  TransferPrefill? prefill,
}) async {
  final moved = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => TransferSheet(viewModel: viewModel, prefill: prefill),
  );
  return moved ?? false;
}

/// From, to, amount and an optional charge (e.g. a MoMo withdrawal fee,
/// recorded as a Fees & charges expense). Money can go to any wallet,
/// including Savings, or to a new wallet made here.
class TransferSheet extends StatefulWidget {
  const TransferSheet({super.key, required this.viewModel, this.prefill});

  final WalletsViewModel viewModel;
  final TransferPrefill? prefill;

  @override
  State<TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<TransferSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: _formatted(widget.prefill?.amount),
  );
  late final _fee = TextEditingController(
    text: _formatted(widget.prefill?.fee),
  );
  late final _note = TextEditingController(text: widget.prefill?.note ?? '');

  String? _from;
  String? _to;

  /// Wallet ids before a new wallet was started here; the one that
  /// appears after is picked as the destination.
  Set<String>? _awaitingNew;

  static String _formatted(double? amount) =>
      amount == null ? '' : formatAmountInput(amount);

  WalletsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    final everyday = _vm.wallets;
    final targets = _vm.transferTargets;
    final prefill = widget.prefill;
    // Defaults: the last wallet (usually the bank) to the first (cash).
    _from = everyday
        .where((w) => w.id == prefill?.fromWalletId)
        .map((w) => w.id)
        .followedBy(everyday.reversed.map((w) => w.id))
        .firstOrNull;
    _to = targets
        .where((w) => w.id == prefill?.toWalletId && w.id != _from)
        .map((w) => w.id)
        .followedBy(targets.where((w) => w.id != _from).map((w) => w.id))
        .firstOrNull;
    _vm.transfer.addListener(_onSaved);
    _vm.addListener(_onWalletsChanged);
  }

  @override
  void dispose() {
    _vm.transfer.removeListener(_onSaved);
    _vm.removeListener(_onWalletsChanged);
    _amount.dispose();
    _fee.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onSaved() {
    final transfer = _vm.transfer;
    if (!mounted) return;
    if (transfer.completed) {
      transfer.clearResult();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Money moved')));
    } else {
      setState(() {});
    }
  }

  /// Picks up a wallet made with "New wallet".
  void _onWalletsChanged() {
    if (!mounted) return;
    final before = _awaitingNew;
    if (before != null) {
      final added = _vm.transferTargets
          .where((w) => !before.contains(w.id))
          .firstOrNull;
      if (added != null) {
        _awaitingNew = null;
        if (added.id != _from) _to = added.id;
      }
    }
    setState(() {});
  }

  /// Picking the wallet already on the other side swaps them.
  void _pickFrom(Wallet wallet) => setState(() {
    if (wallet.id == _to) _to = _from;
    _from = wallet.id;
  });

  void _pickTo(Wallet wallet) => setState(() {
    if (wallet.id == _from) {
      final swap = _to;
      _from = (swap != null && _vm.wallets.any((w) => w.id == swap))
          ? swap
          : null;
    }
    _to = wallet.id;
  });

  Future<void> _newWallet() async {
    _awaitingNew = {for (final w in _vm.transferTargets) w.id};
    await showWalletSheet(context, viewModel: _vm);
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final from = _from;
    final to = _to;
    if (from == null || to == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _vm.transfer.execute((
      fromWalletId: from,
      toWalletId: to,
      amount: _amount.text,
      fee: _fee.text,
      note: _note.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    const amountKeyboard = TextInputType.numberWithOptions(decimal: true);
    final ready = _from != null && _to != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Dimens.screenPadding,
            0,
            Dimens.screenPadding,
            Dimens.screenPadding,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Move money', style: context.text.sectionTitle),
                const SizedBox(height: Dimens.gapL),
                Text('From', style: context.text.fieldLabel),
                const SizedBox(height: Dimens.gapS),
                WalletPicker(
                  wallets: _vm.wallets,
                  selectedId: _from,
                  onSelected: _pickFrom,
                ),
                const SizedBox(height: Dimens.gapL),
                Text('To', style: context.text.fieldLabel),
                const SizedBox(height: Dimens.gapS),
                WalletPicker(
                  wallets: _vm.transferTargets,
                  selectedId: _to,
                  onSelected: _pickTo,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _newWallet,
                    icon: const Icon(
                      Icons.add_rounded,
                      size: Dimens.iconSizeSmall,
                    ),
                    label: const Text('New wallet'),
                  ),
                ),
                const SizedBox(height: Dimens.gapS),
                LabeledTextField(
                  label: 'Amount (ZMW)',
                  controller: _amount,
                  hint: 'e.g. 500',
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: amountKeyboard,
                  validator: _vm.validateTransferAmount,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Charge (optional)',
                  controller: _fee,
                  hint: 'e.g. 8.50',
                  helper: 'Withdrawal or transfer fee, saved as an expense',
                  prefixIcon: Icons.receipt_outlined,
                  keyboardType: amountKeyboard,
                  validator: _vm.validateFee,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Note (optional)',
                  controller: _note,
                  hint: 'e.g. Agent withdrawal',
                  prefixIcon: Icons.notes_rounded,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Dimens.sectionGap + 4),
                PrimaryButton(
                  label: 'Move money',
                  loading: _vm.transfer.running,
                  onPressed: ready ? _submit : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
