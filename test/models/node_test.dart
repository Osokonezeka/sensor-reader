import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/node_health.dart';

void main() {
  group('Node', () {
    test('parses /api/nodes response example accurately', () {
      final response = <String, dynamic>{
        'nodes': <String, dynamic>{
          'G0zwXV': <String, dynamic>{
            'sensors': <String, dynamic>{
              'jv11hk': <dynamic>[
                <String, dynamic>{
                  'unit': '',
                  'type': 106,
                  'raw': 6125,
                  'value': 61.25,
                },
              ],
            },
            'age_s': 1,
            'seq': 0,
            'rssi_dbm': -79,
            'updated_at': 4616,
            'vbat_v': 4,
            'snr_db': 12,
            'node_id': 'G0zwXV',
          },
        },
      };

      final nodes = Node.parseNodesResponse(response);
      expect(nodes.keys, contains('G0zwXV'));

      final node = nodes['G0zwXV']!;
      expect(node.nodeId, 'G0zwXV');
      expect(node.ageS, 1);
      expect(node.seq, 0);
      expect(node.rssiDbm, -79);
      expect(node.updatedAt, 4616);
      expect(node.vbatV, 4.0);
      expect(node.snrDb, 12.0);
      expect(node.signalQuality, SignalQuality.acceptable);
      expect(node.batteryPercent, closeTo(71.428571, 1e-5));

      final readings = node.sensors['jv11hk']!;
      expect(readings, hasLength(1));
      expect(readings.first.displayName, 'DS18B20');
      expect(readings.first.displayUnit, '°C');
      expect(readings.first.value, 61.25);
    });

    test('parses node with empty sensors map', () {
      final node = Node.fromJson(<String, dynamic>{
        'sensors': <String, dynamic>{},
        'age_s': 0,
        'seq': 1,
        'rssi_dbm': -60,
        'updated_at': 100,
        'vbat_v': 4.2,
        'snr_db': 15.0,
        'node_id': 'EMPTY1',
      });

      expect(node.sensors, isEmpty);
      expect(node.batteryPercent, 100.0);
      expect(node.signalQuality, SignalQuality.excellent);
    });

    test('returns unmodifiable collections', () {
      final nodes = Node.parseNodesResponse(<String, dynamic>{
        'nodes': <String, dynamic>{
          'N1': <String, dynamic>{
            'sensors': <String, dynamic>{
              's1': <dynamic>[
                <String, dynamic>{
                  'unit': '',
                  'type': 101,
                  'raw': 2150,
                  'value': 21.5,
                },
              ],
            },
            'age_s': 2,
            'seq': 3,
            'rssi_dbm': -70,
            'updated_at': 500,
            'vbat_v': 3.5,
            'snr_db': 6.9,
            'node_id': 'N1',
          },
        },
      });

      expect(() => nodes.clear(), throwsUnsupportedError);
      expect(() => nodes['N1']!.sensors.clear(), throwsUnsupportedError);
      expect(() => nodes['N1']!.sensors['s1']!.clear(), throwsUnsupportedError);
    });

    test('parses float rssi_dbm, age_s, updated_at, and null/missing seq', () {
      final node = Node.fromJson(<String, dynamic>{
        'sensors': <String, dynamic>{},
        'age_s': 2.7,
        'seq': null,
        'rssi_dbm': -79.5,
        'updated_at': 4616.4,
        'vbat_v': 3.9,
        'snr_db': 11.5,
        'node_id': 'FLOAT1',
      });

      expect(node.rssiDbm, -79.5);
      expect(node.ageS, 2);
      expect(node.updatedAt, 4616);
      expect(node.seq, 0);
      expect(node.snrDb, 11.5);
    });

    test('throws FormatException for malformed responses and nodes', () {
      expect(
        () => Node.parseNodesResponse(<String, dynamic>{}),
        throwsFormatException,
      );
      expect(
        () => Node.parseNodesResponse(<String, dynamic>{
          'nodes': <String, dynamic>{'bad': 'not-an-object'},
        }),
        throwsFormatException,
      );
      expect(
        () => Node.fromJson(<String, dynamic>{'node_id': 'MISSING_FIELDS'}),
        throwsFormatException,
      );
    });
  });
}
