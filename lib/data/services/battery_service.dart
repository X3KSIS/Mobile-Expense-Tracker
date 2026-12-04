import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android's battery optimisation for this app. While it is on, the phone
/// may stop the app in the background and payment messages are missed.
/// Stateless; only repositories use it. Elsewhere it reports unrestricted.
class BatteryService {
  const BatteryService();

  static const MethodChannel _channel = MethodChannel(
    'expense_tracker/battery',
  );

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Whether the phone leaves the app running in the background.
  Future<bool> isUnrestricted() async {
    if (!isSupported) return true;
    try {
      return await _channel.invokeMethod<bool>('isUnrestricted') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return true;
    }
  }

  /// Opens the phone's battery optimisation list, where the user picks
  /// this app and turns optimisation off (or the app's settings page on
  /// phones without that list). The answer comes back later: check again
  /// when the app resumes.
  Future<void> requestUnrestricted() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('requestUnrestricted');
    } on PlatformException {
      // Nothing to open.
    } on MissingPluginException {
      // Tests.
    }
  }
}
