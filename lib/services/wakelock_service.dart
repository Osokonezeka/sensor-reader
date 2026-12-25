import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class WakelockService {
  const WakelockService._();

  static Future<void> setEnabled(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } on PlatformException {
      // Wakelock is best-effort on unsupported platforms or tests.
    } on MissingPluginException {
      // Wakelock plugin unavailable in headless/test environments.
    }
  }
}
