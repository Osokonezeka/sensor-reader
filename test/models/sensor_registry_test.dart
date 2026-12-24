import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/sensor_registry.dart';

void main() {
  group('SensorRegistry', () {
    test('resolves known sensor types to names and units', () {
      final expected = <int, (String, String)>{
        101: ('ATH20', '°C'),
        102: ('ATH20', '%RH'),
        103: ('BMP280', '°C'),
        104: ('BMP280', 'hPa'),
        106: ('DS18B20', '°C'),
      };

      expected.forEach((type, pair) {
        final info = SensorRegistry.resolve(type);
        expect(info.name, pair.$1, reason: 'type $type name');
        expect(info.unit, pair.$2, reason: 'type $type unit');
      });
    });

    test('returns null from lookup for unknown type', () {
      expect(SensorRegistry.lookup(999), isNull);
    });

    test('falls back for unknown sensor types', () {
      final emptyUnit = SensorRegistry.resolve(999);
      expect(emptyUnit.name, 'Sensor #999');
      expect(emptyUnit.unit, '');

      final withUnit = SensorRegistry.resolve(999, fallbackUnit: 'ppm');
      expect(withUnit.name, 'Sensor #999');
      expect(withUnit.unit, 'ppm');
    });
  });
}
