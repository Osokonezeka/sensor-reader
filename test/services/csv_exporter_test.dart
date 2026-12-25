import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/historical_reading.dart';
import 'package:sensor_reader/services/csv_exporter.dart';

void main() {
  group('escapeCsvField', () {
    test('leaves plain values unquoted', () {
      expect(escapeCsvField('ATH20'), 'ATH20');
      expect(escapeCsvField('23.5'), '23.5');
      expect(escapeCsvField('°C'), '°C');
    });

    test('quotes and escapes commas, double quotes, and line breaks', () {
      expect(escapeCsvField('Room, 1'), '"Room, 1"');
      expect(escapeCsvField('Sensor "A"'), '"Sensor ""A"""');
      expect(escapeCsvField('line1\nline2'), '"line1\nline2"');
      expect(escapeCsvField('line1\r\nline2'), '"line1\r\nline2"');
    });
  });

  group('buildReadingsCsv', () {
    test('outputs header only when readings list is empty', () {
      expect(
        buildReadingsCsv(const <HistoricalReading>[]),
        'timestamp_iso,node_id,sensor_id,sensor_name,value,unit',
      );
    });

    test('formats rows sorted ascending with resolved sensor names and units',
        () {
      final t1 = DateTime.utc(2026, 1, 2, 10, 0).millisecondsSinceEpoch;
      final t2 = DateTime.utc(2026, 1, 2, 10, 15).millisecondsSinceEpoch;

      final csv = buildReadingsCsv(<HistoricalReading>[
        HistoricalReading(
          gatewayId: 'gw-1',
          nodeId: 'N1',
          sensorId: 's1',
          type: 102,
          value: 45.2,
          unit: '',
          timestampMs: t2,
        ),
        HistoricalReading(
          gatewayId: 'gw-1',
          nodeId: 'N1',
          sensorId: 's1',
          type: 101,
          value: 21.5,
          unit: '°C',
          timestampMs: t1,
        ),
      ]);

      final lines = csv.split('\n');
      expect(lines, hasLength(3));
      expect(
        lines[0],
        'timestamp_iso,node_id,sensor_id,sensor_name,value,unit',
      );
      expect(
        lines[1],
        '2026-01-02T10:00:00.000Z,N1,s1,ATH20,21.5,°C',
      );
      expect(
        lines[2],
        '2026-01-02T10:15:00.000Z,N1,s1,ATH20,45.2,%RH',
      );
    });

    test('escapes special characters and uses fallback name for unknown types',
        () {
      final t = DateTime.utc(2026, 1, 2, 12, 30).millisecondsSinceEpoch;

      final csv = buildReadingsCsv(<HistoricalReading>[
        HistoricalReading(
          gatewayId: 'gw-1',
          nodeId: 'node, "1"',
          sensorId: 's\n2',
          type: 999,
          value: 7.0,
          unit: 'ppm,v',
          timestampMs: t,
        ),
      ]);

      expect(
        csv,
        'timestamp_iso,node_id,sensor_id,sensor_name,value,unit\n'
        '2026-01-02T12:30:00.000Z,"node, ""1""","s\n2",Sensor #999,7.0,"ppm,v"',
      );
    });
  });

  group('sanitizeCsvFileNameSegment', () {
    test('replaces unsafe filename characters and handles empty input', () {
      expect(sanitizeCsvFileNameSegment('G0zwXV'), 'G0zwXV');
      expect(sanitizeCsvFileNameSegment('node/1:test *?'), 'node_1_test___');
      expect(sanitizeCsvFileNameSegment(''), 'node');
    });
  });
}
