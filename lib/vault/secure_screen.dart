import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Blocks screenshots/screen recording and hides the app preview in the
/// recent-apps screen while vault screens are visible (Android FLAG_SECURE).
/// Reference counted so nested vault screens work correctly.
class SecureScreen {
  static const _channel = MethodChannel('flexculator/secure_screen');
  static int _count = 0;

  static Future<void> enable() async {
    _count++;
    if (_count == 1) await _set(true);
  }

  static Future<void> disable() async {
    if (_count == 0) return;
    _count--;
    if (_count == 0) await _set(false);
  }

  static Future<void> _set(bool secure) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('setSecure', secure);
    } on PlatformException catch (e) {
      debugPrint('SecureScreen: $e');
    } on MissingPluginException {
      // Not available (e.g. in widget tests).
    }
  }
}
