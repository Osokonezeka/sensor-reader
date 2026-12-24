import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/sensor_reading.dart';

void main() {
  group('SensorReading', () {
    test('parses reading and resolves unit from registry when empty', () {
      final reading = SensorReading.fromJson(<String, dynamic>{
        'unit': '',
        'type': 106,
        'raw': 6125,
        'value': 61.25,
      });

      expect(reading.unit, '');
      expect(reading.type, 106);
      expect(reading.raw, 6125);
      expect(reading.value, 61.25);
      expect(reading.displayName, 'DS18B20');
      expect(reading.displayUnit, '°C');
    });

    test('preserves non-empty unit from JSON', () {
      final reading = SensorReading.fromJson(<String, dynamic>{
        'unit': '°F',
        'type': 106,
        'raw': 6125,
        'value': 142.25,
      });

      expect(reading.displayName, 'DS18B20');
      expect(reading.displayUnit, '°F');
    });

    test('resolves unit from registry when JSON unit is whitespace or null',
        () {
      final whitespace = SensorReading.fromJson(<String, dynamic>{
        'unit': '   ',
        'type': 104,
        'raw': 101325,
        'value': 1013.25,
      });
      final missing = SensorReading.fromJson(<String, dynamic>{
        'type': 102,
        'raw': 5500,
        'value': 55,
      });

      expect(whitespace.displayName, 'BMP280');
      expect(whitespace.displayUnit, 'hPa');
      expect(missing.displayName, 'ATH20');
      expect(missing.displayUnit, '%RH');
      expect(missing.value, 55.0);
    });

    test('uses fallback name and JSON unit for unknown sensor types', () {
      final withUnit = SensorReading.fromJson(<String, dynamic>{
        'unit': 'ppm',
        'type': 999,
        'raw': 420,
        'value': 420,
      });
      final withoutUnit = SensorReading.fromJson(<String, dynamic>{
        'unit': '',
        'type': 500,
        'raw': 10,
        'value': 1.0,
      });

      expect(withUnit.displayName, 'Sensor #999');
      expect(withUnit.displayUnit, 'ppm');
      expect(withoutUnit.displayName, 'Sensor #500');
      expect(withoutUnit.displayUnit, '');
    });

    test('throws FormatException on invalid field types', () {
      expect(
        () => SensorReading.fromJson(<String, dynamic>{
          'unit': 123,
          'type': 106,
          'raw': 1,
          'value': 1,
        }),
        throwsFormatException,
      );
      expect(
        () => SensorReading.fromJson(<String, dynamic>{
          'unit': '',
          'type': '106',
          'raw': 1,
          'value': 1,
        }),
        throwsFormatException,
      );
      expect(
        () => SensorReading.fromJson(<String, dynamic>{
          'unit': '',
          'type': 106,
          'raw': 'bad',
          'value': 1,
        }),
        throwsFormatException,
      );
      expect(
        () => SensorReading.fromJson(<String, dynamic>{
          'unit': '',
          'type': 106,
          'raw': 1,
          'value': 'bad',
        }),
        throwsFormatException,
      );
    });
  });
}
