import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:notification_listener_service/notification_listener_service.dart';

/// A notification shown on the phone, reduced to what the app reads.
typedef PostedNotification = ({
  String packageName,
  String title,
  String content,
  DateTime postedAt,
  bool removed,
});

/// Wraps Android's notification listener (the
/// `notification_listener_service` plugin). Stateless; only repositories
/// use it.
///
/// Notifications arrive only while the app is running. [active] lists the
/// ones still in the tray, to catch up on what arrived while it was
/// closed.
class NotificationListenerClient {
  const NotificationListenerClient();

  /// Notification access exists on Android only.
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> isPermissionGranted() async =>
      isSupported && await NotificationListenerService.isPermissionGranted();

  /// Opens the system "Notification access" settings page. Resolves to
  /// whether access is granted when the user comes back.
  Future<bool> requestPermission() async =>
      isSupported && await NotificationListenerService.requestPermission();

  /// Notifications as they are posted (and removed).
  Stream<PostedNotification> get notifications => isSupported
      ? NotificationListenerService.notificationsStream.map(_toPosted)
      : const Stream.empty();

  /// Notifications currently in the tray.
  ///
  /// Calls the plugin's channel directly: the plugin's own
  /// `getActiveNotifications` throws on every tray notification, because
  /// the list it gets back has no `haveExtraPicture` value and it reads
  /// that as a non-null bool.
  Future<List<PostedNotification>> active() async {
    if (!isSupported) return const [];
    try {
      final result = await methodeChannel.invokeMethod<List<Object?>>(
        'getActiveNotifications',
      );
      return [
        for (final item in result ?? const <Object?>[])
          if (item is Map) fromChannelMap(item),
      ];
    } on PlatformException catch (e) {
      debugPrint('Reading tray notifications failed: $e');
      return const [];
    }
  }

  /// Reads one tray notification as the plugin's Android side sends it.
  /// Any value may be missing.
  @visibleForTesting
  static PostedNotification fromChannelMap(Map<Object?, Object?> map) {
    final postTime = map['postTime'];
    final millis = postTime is int ? postTime : 0;
    return (
      packageName: map['packageName'] as String? ?? '',
      title: map['title'] as String? ?? '',
      content: map['content'] as String? ?? '',
      postedAt: millis > 0
          ? DateTime.fromMillisecondsSinceEpoch(millis)
          : DateTime.now(),
      removed: false,
    );
  }

  static PostedNotification _toPosted(ServiceNotificationEvent e) => (
    packageName: e.packageName,
    title: e.title,
    content: e.content,
    postedAt: e.timestamp > 0 ? e.humanTime : DateTime.now(),
    removed: e.hasRemoved,
  );
}
