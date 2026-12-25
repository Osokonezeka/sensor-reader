import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/historical_reading.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/services/history_service.dart';

class _InMemoryHistoryStore implements HistoryStore {
  final Map<String, Map<String, Object>> _syncStates =
      <String, Map<String, Object>>{};
  final List<HistoricalReading> _readings = <HistoricalReading>[];
  int _nextId = 1;

  String _syncKey(String gatewayId, String nodeId) => '$gatewayId::$nodeId';

  @override
  Future<Map<String, Object?>?> getSyncState(
    String gatewayId,
    String nodeId,
  ) async {
    return _syncStates[_syncKey(gatewayId, nodeId)];
  }

  @override
  Future<void> upsertSyncState({
    required String gatewayId,
    required String nodeId,
    required int updatedAt,
    required int seq,
  }) async {
    _syncStates[_syncKey(gatewayId, nodeId)] = <String, Object>{
      'updated_at': updatedAt,
      'seq': seq,
    };
  }

  @override
  Future<void> insertReadings(List<HistoricalReading> readings) async {
    for (final reading in readings) {
      _readings.add(
        HistoricalReading(
          id: _nextId++,
          gatewayId: reading.gatewayId,
          nodeId: reading.nodeId,
          sensorId: reading.sensorId,
          type: reading.type,
          value: reading.value,
          unit: reading.unit,
          timestampMs: reading.timestampMs,
        ),
      );
    }
  }

  @override
  Future<List<HistoricalReading>> queryReadings({
    required String nodeId,
    required String sensorId,
    required int type,
    required int sinceMs,
  }) async {
    final matched = _readings.where((reading) {
      return reading.nodeId == nodeId &&
          reading.sensorId == sensorId &&
          reading.type == type &&
          reading.timestampMs >= sinceMs;
    }).toList()
      ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return matched;
  }

  @override
  Future<int> countReadings() async => _readings.length;

  @override
  Future<int> getDatabaseSizeBytes() async => _readings.length * 64;

  @override
  Future<List<String>> listNodeIds() async {
    final ids = _readings.map((r) => r.nodeId).toSet().toList()..sort();
    return ids;
  }

  @override
  Future<int> deleteReadingsOlderThan(int cutoffMs) async {
    final before = _readings.length;
    _readings.removeWhere((r) => r.timestampMs < cutoffMs);
    return before - _readings.length;
  }

  @override
  Future<int> deleteReadingsForNode(String nodeId) async {
    final before = _readings.length;
    _readings.removeWhere((r) => r.nodeId == nodeId);
    _syncStates.removeWhere((key, _) => key.endsWith('::$nodeId'));
    return before - _readings.length;
  }

  @override
  Future<int> clearAllReadings() async {
    final before = _readings.length;
    _readings.clear();
    _syncStates.clear();
    return before;
  }

  @override
  Future<void> close() async {}
}

Node _buildNode({
  String nodeId = 'G0zwXV',
  int updatedAt = 1000,
  int seq = 1,
  double tempValue = 21.5,
}) {
  return Node(
    nodeId: nodeId,
    ageS: 1,
    seq: seq,
    rssiDbm: -75,
    updatedAt: updatedAt,
    vbatV: 4.0,
    snrDb: 12.0,
    sensors: <String, List<SensorReading>>{
      's1': const <SensorReading>[
        SensorReading(unit: '', type: 101, raw: 2150, value: 21.5),
        SensorReading(unit: '', type: 102, raw: 5000, value: 50.0),
      ],
      's2': <SensorReading>[
        SensorReading(
          unit: '',
          type: 106,
          raw: (tempValue * 100).round(),
          value: tempValue,
        ),
      ],
    },
  );
}

void main() {
  late _InMemoryHistoryStore store;
  late HistoryService history;

  setUp(() {
    store = _InMemoryHistoryStore();
    history = HistoryService(store);
  });

  group('HistoryService saving and deduplication', () {
    test('saves readings with resolved units and timestamps', () async {
      final timestamp = DateTime.utc(2026, 12, 24, 12, 0);
      final inserted = await history.saveNodeReadings(
        'gw-1',
        _buildNode(tempValue: 22.25),
        recordedAt: timestamp,
      );

      expect(inserted, 3);
      final tempRows = await history.getReadings(
        nodeId: 'G0zwXV',
        sensorId: 's2',
        type: 106,
        days: 1,
        now: timestamp,
      );
      expect(tempRows, hasLength(1));
      expect(tempRows.first.id, isNotNull);
      expect(tempRows.first.gatewayId, 'gw-1');
      expect(tempRows.first.value, 22.25);
      expect(tempRows.first.unit, '°C');
      expect(tempRows.first.timestampMs, timestamp.millisecondsSinceEpoch);
    });

    test('skips duplicates when updated_at and seq have not changed', () async {
      final node = _buildNode(updatedAt: 5000, seq: 3);
      final first = await history.saveNodeReadings('gw-1', node);
      final second = await history.saveNodeReadings('gw-1', node);

      expect(first, 3);
      expect(second, 0);
    });

    test('saves again when seq or updated_at changes', () async {
      final now = DateTime.utc(2026, 12, 24, 12, 0);
      await history.saveNodeReadings(
        'gw-1',
        _buildNode(updatedAt: 100, seq: 1, tempValue: 20.0),
        recordedAt: now.subtract(const Duration(minutes: 10)),
      );
      final seqChanged = await history.saveNodeReadings(
        'gw-1',
        _buildNode(updatedAt: 100, seq: 2, tempValue: 20.5),
        recordedAt: now.subtract(const Duration(minutes: 5)),
      );
      final updatedChanged = await history.saveNodeReadings(
        'gw-1',
        _buildNode(updatedAt: 105, seq: 2, tempValue: 21.0),
        recordedAt: now,
      );

      expect(seqChanged, 3);
      expect(updatedChanged, 3);
      final rows = await history.getReadings(
        nodeId: 'G0zwXV',
        sensorId: 's2',
        type: 106,
        days: 1,
        now: now,
      );
      expect(rows.map((row) => row.value).toList(), <double>[20.0, 20.5, 21.0]);
    });

    test('tracks deduplication independently per gateway', () async {
      final node = _buildNode(updatedAt: 100, seq: 1);
      final first = await history.saveNodeReadings('gw-1', node);
      final second = await history.saveNodeReadings('gw-2', node);

      expect(first, 3);
      expect(second, 3);
    });
  });

  group('HistoryService time-range queries', () {
    test('filters readings by 1, 3, 7, and 30 days sorted ascending', () async {
      final now = DateTime.utc(2026, 12, 31, 12, 0);
      final offsets = <int, double>{
        0: 14.0,
        29: 11.0,
        2: 13.0,
        35: 10.0,
        6: 12.0,
      };

      var seq = 1;
      for (final entry in offsets.entries) {
        await history.saveNodeReadings(
          'gw-1',
          _buildNode(updatedAt: seq, seq: seq, tempValue: entry.value),
          recordedAt: now.subtract(Duration(days: entry.key, hours: 1)),
        );
        seq++;
      }

      Future<List<double>> queryValues(int days) async {
        final rows = await history.getReadings(
          nodeId: 'G0zwXV',
          sensorId: 's2',
          type: 106,
          days: days,
          now: now,
        );
        return rows.map((row) => row.value).toList();
      }

      expect(await queryValues(1), <double>[14.0]);
      expect(await queryValues(3), <double>[13.0, 14.0]);
      expect(await queryValues(7), <double>[12.0, 13.0, 14.0]);
      expect(await queryValues(30), <double>[11.0, 12.0, 13.0, 14.0]);
    });

    test('throws ArgumentError for unsupported day range', () async {
      expect(
        () => history.getReadings(
          nodeId: 'G0zwXV',
          sensorId: 's2',
          type: 106,
          days: 14,
        ),
        throwsArgumentError,
      );
    });
  });

  group('HistoricalReading serialization', () {
    test('round-trips map serialization and omits null id', () {
      const unsaved = HistoricalReading(
        gatewayId: 'gw-1',
        nodeId: 'G0zwXV',
        sensorId: 's1',
        type: 101,
        value: 21.5,
        unit: '°C',
        timestampMs: 123456,
      );

      final map = unsaved.toMap();
      expect(map.containsKey('id'), isFalse);

      final restored = HistoricalReading.fromMap(<String, Object?>{
        ...map,
        'id': 42,
      });
      expect(restored.id, 42);
      expect(restored.gatewayId, 'gw-1');
      expect(restored.nodeId, 'G0zwXV');
      expect(restored.sensorId, 's1');
      expect(restored.type, 101);
      expect(restored.value, 21.5);
      expect(restored.unit, '°C');
      expect(restored.timestampMs, 123456);
    });
  });

  group('HistoryService retention and clearing', () {
    test('prunes readings older than retention days and skips when unlimited',
        () async {
      final now = DateTime.utc(2026, 12, 31, 12, 0);
      await history.saveNodeReadings(
        'gw-1',
        _buildNode(nodeId: 'N1', updatedAt: 1, seq: 1),
        recordedAt: now.subtract(const Duration(days: 40)),
      );
      await history.saveNodeReadings(
        'gw-1',
        _buildNode(nodeId: 'N1', updatedAt: 2, seq: 2),
        recordedAt: now.subtract(const Duration(days: 10)),
      );

      expect(await history.countReadings(), 6);
      // 0 = Unlimited -> deletes nothing.
      expect(await history.pruneOlderThanDays(0, now: now), 0);
      expect(await history.countReadings(), 6);

      // 30-day retention removes the 40-day-old batch (3 readings).
      expect(await history.pruneOlderThanDays(30, now: now), 3);
      expect(await history.countReadings(), 3);
    });

    test('clears history for a single node without affecting others', () async {
      await history.saveNodeReadings('gw-1', _buildNode(nodeId: 'N1'));
      await history.saveNodeReadings('gw-1', _buildNode(nodeId: 'N2'));

      expect(await history.listNodeIds(), <String>['N1', 'N2']);
      expect(await history.clearNodeHistory('N1'), 3);
      expect(await history.listNodeIds(), <String>['N2']);
      expect(await history.countReadings(), 3);

      // Sync state for N1 is cleared too so the same packet can be re-saved.
      expect(
          await history.saveNodeReadings('gw-1', _buildNode(nodeId: 'N1')), 3);
    });

    test('clears all history across all nodes', () async {
      await history.saveNodeReadings('gw-1', _buildNode(nodeId: 'N1'));
      await history.saveNodeReadings('gw-1', _buildNode(nodeId: 'N2'));

      expect(await history.clearAllHistory(), 6);
      expect(await history.countReadings(), 0);
      expect(await history.listNodeIds(), isEmpty);
    });
  });
}
