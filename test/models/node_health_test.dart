import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/node_health.dart';

void main() {
  group('calculateBatteryPercent', () {
    test('clamps values below minimum and above maximum', () {
      expect(calculateBatteryPercent(3.0), 0.0);
      expect(calculateBatteryPercent(3.5), 0.0);
      expect(calculateBatteryPercent(4.2), 100.0);
      expect(calculateBatteryPercent(4.5), 100.0);
    });

    test('interpolates linearly between 3.5 V and 4.2 V', () {
      expect(calculateBatteryPercent(3.85), closeTo(50.0, 1e-9));
      expect(calculateBatteryPercent(4.0), closeTo(71.428571, 1e-5));
    });
  });

  group('classifySignalQuality', () {
    test('classifies SNR boundaries correctly', () {
      expect(classifySignalQuality(-5.0), SignalQuality.poor);
      expect(classifySignalQuality(6.9), SignalQuality.poor);
      expect(classifySignalQuality(7.0), SignalQuality.acceptable);
      expect(classifySignalQuality(14.9), SignalQuality.acceptable);
      expect(classifySignalQuality(15.0), SignalQuality.excellent);
      expect(classifySignalQuality(20.0), SignalQuality.excellent);
    });
  });
}
