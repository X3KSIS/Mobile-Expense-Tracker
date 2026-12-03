/// What the app needs the phone to allow.
enum PhonePermission {
  /// Notification access: reads MoMo and bank payment messages.
  paymentMessages,

  /// Showing notifications: reminders and bill alerts.
  notifications,

  /// No battery restriction: keeps reading payment messages in the
  /// background.
  background,
}

/// Which [PhonePermission]s are allowed on this phone.
class PermissionStatus {
  const PermissionStatus(this.allowed);

  /// Everything allowed (e.g. before checking, or off Android).
  static const PermissionStatus all = PermissionStatus({
    PhonePermission.paymentMessages,
    PhonePermission.notifications,
    PhonePermission.background,
  });

  final Set<PhonePermission> allowed;

  bool isAllowed(PhonePermission p) => allowed.contains(p);

  /// Those still to allow, in [PhonePermission] order.
  List<PhonePermission> get missing => [
    for (final p in PhonePermission.values)
      if (!allowed.contains(p)) p,
  ];

  @override
  bool operator ==(Object other) =>
      other is PermissionStatus &&
      other.allowed.length == allowed.length &&
      other.allowed.containsAll(allowed);

  @override
  int get hashCode => Object.hashAllUnordered(allowed);
}
