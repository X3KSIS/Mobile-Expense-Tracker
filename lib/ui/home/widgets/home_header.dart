import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/themes/dimens.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/header_icon_button.dart';
import '../../core/ui/status_badge.dart';
import '../../core/ui/sun_moon_icon.dart';
import '../../core/ui/user_avatar.dart';
import '../view_models/home_view_model.dart';

/// Avatar, a time-of-day greeting with the user's name (and, when turned
/// on, whether the app is online), the light/dark theme toggle and the
/// notifications bell. Tapping the avatar or the name opens the profile.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.userName,
    required this.greeting,
    required this.displayName,
    required this.initials,
    this.photo,
    this.connection,
    required this.onProfilePressed,
    required this.onNotificationsPressed,
    required this.isDarkMode,
    required this.onDarkModeChanged,
    this.hasUnreadNotifications = false,
  });

  /// Full name, for the profile button's spoken label.
  final String userName;

  /// e.g. "Good morning".
  final String greeting;

  /// What to call the user, e.g. "Paul".
  final String displayName;
  final String initials;
  final Uint8List? photo;

  /// The mark next to the name, or null for none.
  final ConnectionMark? connection;
  final VoidCallback onProfilePressed;
  final VoidCallback onNotificationsPressed;
  final bool hasUnreadNotifications;

  /// Whether the dark theme is showing; the toggle shows a moon when true.
  final bool isDarkMode;
  final ValueChanged<bool> onDarkModeChanged;

  @override
  Widget build(BuildContext context) {
    final status = connection;
    final spokenStatus = status == null ? '' : ', ${connectionLabel(status)}';
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: 'Profile',
            child: Semantics(
              button: true,
              label: 'Profile, $userName$spokenStatus',
              excludeSemantics: true,
              child: InkWell(
                onTap: onProfilePressed,
                borderRadius: BorderRadius.circular(Dimens.radiusButton),
                child: Row(
                  children: [
                    UserAvatar(initials: initials, photo: photo),
                    const SizedBox(width: Dimens.gapM),
                    Expanded(
                      child: _GreetingAndName(
                        greeting: greeting,
                        displayName: displayName,
                        connection: status,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: Dimens.gapM),
        HeaderIconButton(
          tooltip: isDarkMode ? 'Switch to light mode' : 'Switch to dark mode',
          onPressed: () => onDarkModeChanged(!isDarkMode),
          child: SunMoonIcon(isMoon: isDarkMode),
        ),
        const SizedBox(width: Dimens.gapS),
        HeaderIconButton(
          icon: Icons.notifications_none_rounded,
          tooltip: hasUnreadNotifications
              ? 'Notifications, new'
              : 'Notifications',
          showBadge: hasUnreadNotifications,
          onPressed: onNotificationsPressed,
        ),
      ],
    );
  }

  /// What the mark means, for tooltips and screen readers.
  static String connectionLabel(ConnectionMark mark) => switch (mark) {
    ConnectionMark.online => 'Online',
    ConnectionMark.notSyncing => "Online, but couldn't sync",
    ConnectionMark.offline => 'Offline',
  };
}

class _GreetingAndName extends StatelessWidget {
  const _GreetingAndName({
    required this.greeting,
    required this.displayName,
    required this.connection,
  });

  final String greeting;
  final String displayName;
  final ConnectionMark? connection;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(greeting, style: textTheme.labelMedium),
        const SizedBox(height: 2),
        Row(
          children: [
            Flexible(
              child: Text(
                displayName,
                style: textTheme.titleLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            FadeSwitcher(
              alignment: Alignment.centerLeft,
              child: _ConnectionDot(
                key: ValueKey(connection),
                connection: connection,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A small status mark: a green circle with a check when online, a red
/// octagon with a cross when offline, an amber triangle when online but
/// not syncing. Shape and glyph differ, so it never relies on colour.
class _ConnectionDot extends StatelessWidget {
  const _ConnectionDot({super.key, required this.connection});

  final ConnectionMark? connection;

  @override
  Widget build(BuildContext context) {
    final mark = connection;
    if (mark == null) return const SizedBox.shrink();
    final tone = switch (mark) {
      ConnectionMark.online => StatusTone.success,
      ConnectionMark.notSyncing => StatusTone.warning,
      ConnectionMark.offline => StatusTone.danger,
    };
    return Padding(
      padding: const EdgeInsets.only(left: Dimens.gapS),
      child: Tooltip(
        message: HomeHeader.connectionLabel(mark),
        child: StatusMark(tone: tone, size: 14),
      ),
    );
  }
}
