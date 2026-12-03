import 'package:flutter/widgets.dart';

import '../../../domain/models/phone_permission.dart';
import '../../services/battery_service.dart';
import '../../services/local_notification_service.dart';
import '../../services/notification_listener_client.dart';
import 'permission_repository.dart';

/// [PermissionRepository] reading Android's settings: notification
/// access, showing notifications and the battery restriction.
class PermissionRepositoryPhone extends PermissionRepository
    with WidgetsBindingObserver {
  PermissionRepositoryPhone({
    required this._notifications,
    this._listener = const NotificationListenerClient(),
    this._battery = const BatteryService(),
  }) {
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  final LocalNotificationService _notifications;
  final NotificationListenerClient _listener;
  final BatteryService _battery;

  PermissionStatus _status = PermissionStatus.all;
  bool _disposed = false;

  @override
  bool get isSupported => _listener.isSupported;

  @override
  PermissionStatus get status => _status;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  Future<void> refresh() async {
    if (!isSupported) return;
    await _notifications.initialize();
    final (messages, notifications, background) = await (
      _listener.isPermissionGranted(),
      _notifications.areEnabled(),
      _battery.isUnrestricted(),
    ).wait;
    final status = PermissionStatus({
      if (messages) PhonePermission.paymentMessages,
      if (notifications) PhonePermission.notifications,
      if (background) PhonePermission.background,
    });
    if (_disposed || status == _status) return;
    _status = status;
    notifyListeners();
  }

  @override
  Future<void> request(PhonePermission permission) async {
    if (!isSupported) return;
    switch (permission) {
      case PhonePermission.paymentMessages:
        await _listener.requestPermission();
      case PhonePermission.notifications:
        await _notifications.initialize();
        await _notifications.requestPermission();
      case PhonePermission.background:
        await _battery.requestUnrestricted();
    }
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
