import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/historical_reading.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/models/trend.dart';

HistoricalReading _reading(double value, DateTime time) {
  return HistoricalReading(
    gatewayId: 'gw-1',
    nodeId: 'N1',
    sensorId: 's1',
    type: 101,
    value: value,
    unit: '°C',
    timestampMs: time.toUtc().millisecondsSinceEpoch,
  );
}

void main() {
  final base = DateTime.utc(2026, 1, 1, 12, 0);

  group('findPrimarySensor', () {
    test('prefers temperature over humidity and pressure', () {
      const node = Node(
        nodeId: 'N1',
        ageS: 1,
        seq: 1,
        rssiDbm: -70,
        updatedAt: 100,
        vbatV: 4.0,
        snrDb: 12,
        sensors: <String, List<SensorReading>>{
          'hum': <SensorReading>[
            SensorReading(unit: '%RH', type: 102, raw: 0, value: 45),
          ],
          'temp': <SensorReading>[
            SensorReading(unit: '°C', type: 101, raw: 0, value: 22),
          ],
        },
      );

      final primary = findPrimarySensor(node);
      expect(primary, isNotNull);
      expect(primary!.sensorId, 'temp');
      expect(primary.reading.displayUnit, '°C');
    });

    test('falls back to humidity or pressure and returns null when absent', () {
      const humNode = Node(
        nodeId: 'N2',
        ageS: 1,
        seq: 1,
        rssiDbm: -70,
        updatedAt: 100,
        vbatV: 4.0,
        snrDb: 12,
        sensors: <String, List<SensorReading>>{
          'hum': <SensorReading>[
            SensorReading(unit: '%RH', type: 102, raw: 0, value: 50),
          ],
        },
      );
      expect(findPrimarySensor(humNode)?.reading.displayUnit, '%RH');

      const emptyNode = Node(
        nodeId: 'N3',
        ageS: 1,
        seq: 1,
        rssiDbm: -70,
        updatedAt: 100,
        vbatV: 4.0,
        snrDb: 12,
        sensors: <String, List<SensorReading>>{},
      );
      expect(findPrimarySensor(emptyNode), isNull);
    });
  });

  group('computeTrendDirection', () {
    test('returns null with fewer than 2 points', () {
      expect(computeTrendDirection(const <HistoricalReading>[]), isNull);
      expect(computeTrendDirection(<HistoricalReading>[_reading(20, base)]),
          isNull);
    });

    test('returns null when no earlier point falls inside trend window', () {
      final readings = <HistoricalReading>[
        _reading(20.0, base),
        _reading(25.0, base.add(const Duration(minutes: 45))),
      ];
      expect(computeTrendDirection(readings), isNull);
    });

    test('detects rising trend above deadband', () {
      final readings = <HistoricalReading>[
        _reading(20.0, base),
        _reading(20.3, base.add(const Duration(minutes: 20))),
      ];
      expect(computeTrendDirection(readings), TrendDirection.rising);
    });

    test('detects falling trend below negative deadband', () {
      final readings = <HistoricalReading>[
        _reading(20.0, base),
        _reading(19.7, base.add(const Duration(minutes: 20))),
      ];
      expect(computeTrendDirection(readings), TrendDirection.falling);
    });

    test('treats changes within ±0.2 deadband as stable', () {
      final readings = <HistoricalReading>[
        _reading(20.0, base),
        _reading(20.2, base.add(const Duration(minutes: 15))),
      ];
      expect(computeTrendDirection(readings), TrendDirection.stable);

      final slightlyDown = <HistoricalReading>[
        _reading(20.0, base),
        _reading(19.8, base.add(const Duration(minutes: 15))),
      ];
      expect(computeTrendDirection(slightlyDown), TrendDirection.stable);
    });

    test('uses oldest point within the 30-minute window even if unsorted', () {
      final readings = <HistoricalReading>[
        _reading(22.0, base.add(const Duration(minutes: 30))),
        _reading(10.0, base.subtract(const Duration(hours: 2))),
        _reading(21.0, base.add(const Duration(minutes: 15))),
        _reading(20.0, base),
      ];
      expect(computeTrendDirection(readings), TrendDirection.rising);
    });
  });
}
