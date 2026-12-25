import 'package:flutter/services.dart';

class BatterySettingsService {
  static const MethodChannel _channel = MethodChannel('sensor_reader/platform');
  static const String openBatteryOptimizationMethod =
      'openBatteryOptimizationSettings';

  const BatterySettingsService._();

  static Future<bool> openBatteryOptimizationSettings() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        openBatteryOptimizationMethod,
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
