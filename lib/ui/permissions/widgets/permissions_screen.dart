import 'package:flutter/material.dart';

import '../../../domain/models/phone_permission.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/status_badge.dart';
import '../view_models/permissions_view_model.dart';

/// What each permission is for, in the user's words.
typedef _Info = ({IconData icon, String title, String why});

_Info _infoFor(PhonePermission p) => switch (p) {
  PhonePermission.paymentMessages => (
    icon: Icons.sms_outlined,
    title: 'Read payment messages',
    why:
        'Notification access lets the app see MoMo and bank messages as '
        'they arrive, so payments fill in for you. Nothing else is read '
        'or sent anywhere.',
  ),
  PhonePermission.notifications => (
    icon: Icons.notifications_none_rounded,
    title: 'Show notifications',
    why: 'For your daily reminder to record spending and bill alerts.',
  ),
  PhonePermission.background => (
    icon: Icons.battery_charging_full_rounded,
    title: 'Run in the background',
    why:
        'Stops the phone closing the app to save battery, which would '
        'miss payment messages. Allow opens the battery list: choose All '
        "apps, find Expense Tracker and pick Don't optimise (or "
        'Unrestricted). On TECNO phones, also turn on Auto-start for the '
        'app in Phone Master.',
  ),
};

/// Phone permissions: each one, whether it is allowed, and Allow. Checks
/// again when the user comes back from the phone's settings.
class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({super.key, required this.viewModel});

  final PermissionsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([viewModel, viewModel.request]),
          builder: (context, _) {
            final next = viewModel.next;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                Dimens.screenPadding,
                Dimens.gapL,
                Dimens.screenPadding,
                Dimens.screenPadding,
              ),
              children: [
                const ScreenHeader(title: 'Phone permissions'),
                const SizedBox(height: Dimens.gapS),
                Text(
                  viewModel.isSupported
                      ? 'Allow these so the app works fully on this phone.'
                      : 'This phone needs nothing extra.',
                  style: context.text.body.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
                const SizedBox(height: Dimens.sectionGap),
                ListCard(
                  children: [
                    for (final p in PhonePermission.values)
                      _PermissionRow(
                        key: ValueKey(p),
                        permission: p,
                        allowed: viewModel.isAllowed(p),
                        busy: viewModel.request.running,
                        onAllow: () => viewModel.request.execute(p),
                      ),
                  ],
                ),
                const SizedBox(height: Dimens.sectionGap + Dimens.gapS),
                FadeSwitcher(
                  child: next == null
                      ? const Align(
                          key: ValueKey('done'),
                          alignment: Alignment.centerLeft,
                          child: StatusBadge(
                            tone: StatusTone.success,
                            label: 'Everything is allowed',
                          ),
                        )
                      : PrimaryButton(
                          key: const ValueKey('next'),
                          label: viewModel.missingCount == 1
                              ? 'Allow it'
                              : 'Allow the next one',
                          loading: viewModel.request.running,
                          onPressed: () => viewModel.request.execute(next),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    super.key,
    required this.permission,
    required this.allowed,
    required this.busy,
    required this.onAllow,
  });

  final PhonePermission permission;
  final bool allowed;
  final bool busy;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final info = _infoFor(permission);
    return Padding(
      padding: const EdgeInsets.all(Dimens.gapL),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: info.icon),
          const SizedBox(width: Dimens.gapM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.title, style: context.text.listTitle),
                const SizedBox(height: 2),
                Text(info.why, style: context.text.caption),
                const SizedBox(height: Dimens.gapS),
                FadeSwitcher(
                  child: allowed
                      ? const StatusBadge(
                          key: ValueKey('on'),
                          tone: StatusTone.success,
                          label: 'Allowed',
                        )
                      : Row(
                          key: const ValueKey('off'),
                          children: [
                            const StatusBadge(
                              tone: StatusTone.warning,
                              label: 'Not allowed',
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: busy ? null : onAllow,
                              child: Text(
                                'Allow',
                                semanticsLabel:
                                    'Allow ${info.title.toLowerCase()}',
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
