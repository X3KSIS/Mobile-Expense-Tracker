import 'package:flutter/foundation.dart';

import '../../../data/repositories/permission/permission_repository.dart';
import '../../../domain/models/phone_permission.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// State for Phone permissions: what the phone allows the app, and asking
/// for what is missing. Follows changes made in the phone's settings.
class PermissionsViewModel extends ChangeNotifier {
  PermissionsViewModel({required this._permissionRepository}) {
    _permissionRepository.addListener(_notify);
    request = Command1<void, PhonePermission>(_request);
    _permissionRepository.refresh();
  }

  final PermissionRepository _permissionRepository;

  /// Asks for one permission.
  late final Command1<void, PhonePermission> request;

  bool _disposed = false;

  /// False off Android, where there is nothing to allow.
  bool get isSupported => _permissionRepository.isSupported;

  bool isAllowed(PhonePermission p) =>
      _permissionRepository.status.isAllowed(p);

  /// How many are still to allow.
  int get missingCount => _permissionRepository.status.missing.length;

  bool get allAllowed => missingCount == 0;

  /// The first one still to allow, for "Allow next".
  PhonePermission? get next => _permissionRepository.status.missing.firstOrNull;

  Future<Result<void>> _request(PhonePermission p) async {
    await _permissionRepository.request(p);
    return const Result.ok(null);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _permissionRepository.removeListener(_notify);
    request.dispose();
    super.dispose();
  }
}
