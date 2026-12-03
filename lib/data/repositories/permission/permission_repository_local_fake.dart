import '../../../domain/models/phone_permission.dart';
import 'permission_repository.dart';

/// In-memory [PermissionRepository] for tests: [request] allows what is
/// asked for unless it is in [refused].
class PermissionRepositoryLocalFake extends PermissionRepository {
  PermissionRepositoryLocalFake({
    Set<PhonePermission> allowed = const {},
    this.refused = const {},
    this.isSupported = true,
  }) : _allowed = {...allowed};

  final Set<PhonePermission> _allowed;

  /// What the user says no to.
  final Set<PhonePermission> refused;

  /// How many times each was asked for.
  final Map<PhonePermission, int> requests = {};

  @override
  final bool isSupported;

  @override
  PermissionStatus get status => PermissionStatus({..._allowed});

  @override
  Future<void> refresh() async {}

  @override
  Future<void> request(PhonePermission permission) async {
    requests[permission] = (requests[permission] ?? 0) + 1;
    if (refused.contains(permission)) return;
    _allowed.add(permission);
    notifyListeners();
  }

  /// As if the user changed it in the phone's settings.
  void set(PhonePermission permission, {required bool allowed}) {
    allowed ? _allowed.add(permission) : _allowed.remove(permission);
    notifyListeners();
  }
}
