import 'package:flutter/material.dart';

import '../models/node_health.dart';

Color batteryColorFor(BatteryLevel level, {required bool isDark}) {
  switch (level) {
    case BatteryLevel.high:
      return isDark ? Colors.green.shade300 : Colors.green.shade700;
    case BatteryLevel.medium:
      return isDark ? Colors.orange.shade300 : Colors.orange.shade800;
    case BatteryLevel.low:
      return isDark ? Colors.red.shade300 : Colors.red.shade700;
  }
}

Color signalColorFor(SignalQuality quality, {required bool isDark}) {
  switch (quality) {
    case SignalQuality.excellent:
      return isDark ? Colors.green.shade300 : Colors.green.shade700;
    case SignalQuality.acceptable:
      return isDark ? Colors.orange.shade300 : Colors.orange.shade800;
    case SignalQuality.poor:
      return isDark ? Colors.red.shade300 : Colors.red.shade700;
  }
}

IconData batteryIconFor(int percent) {
  if (percent >= 80) {
    return Icons.battery_full;
  }
  if (percent >= 20) {
    return Icons.battery_4_bar;
  }
  return Icons.battery_alert;
}
