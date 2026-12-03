import 'package:flutter/foundation.dart';

import '../../../domain/models/phone_permission.dart';

/// What the phone allows the app to do. Checks again whenever the app
/// comes back to the front (the user may have changed a setting) and
/// notifies when anything changed.
abstract class PermissionRepository extends ChangeNotifier {
  /// Whether this phone has these permissions at all (Android).
  bool get isSupported;

  /// The last check. Everything counts as allowed until the first one.
  PermissionStatus get status;

  /// Checks again now.
  Future<void> refresh();

  /// Asks for [permission]: a system dialog or the settings page. Checks
  /// again afterwards.
  Future<void> request(PhonePermission permission);
}
