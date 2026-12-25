import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/models/gateway_config.dart';
import 'package:sensor_reader/models/historical_reading.dart';
import 'package:sensor_reader/services/api_client.dart';
import 'package:sensor_reader/services/background_sync_service.dart';
import 'package:sensor_reader/services/history_service.dart';
import 'package:sensor_reader/services/storage_service.dart';

class _InMemoryHistoryStore implements HistoryStore {
  final Map<String, Map<String, Object>> _syncStates =
      <String, Map<String, Object>>{};
  final List<HistoricalReading> readings = <HistoricalReading>[];

  @override
  Future<Map<String, Object?>?> getSyncState(
    String gatewayId,
    String nodeId,
  ) async {
    return _syncStates['$gatewayId::$nodeId'];
  }

  @override
  Future<void> upsertSyncState({
    required String gatewayId,
    required String nodeId,
    required int updatedAt,
    required int seq,
  }) async {
    _syncStates['$gatewayId::$nodeId'] = <String, Object>{
      'updated_at': updatedAt,
      'seq': seq,
    };
  }

  @override
  Future<void> insertReadings(List<HistoricalReading> entries) async {
    readings.addAll(entries);
  }

  @override
  Future<List<HistoricalReading>> queryReadings({
    required String nodeId,
    required String sensorId,
    required int type,
    required int sinceMs,
  }) async {
    return readings.where((r) {
      return r.nodeId == nodeId &&
          r.sensorId == sensorId &&
          r.type == type &&
          r.timestampMs >= sinceMs;
    }).toList();
  }

  @override
  Future<int> countReadings() async => readings.length;

  @override
  Future<int> getDatabaseSizeBytes() async => 0;

  @override
  Future<List<String>> listNodeIds() async =>
      readings.map((r) => r.nodeId).toSet().toList()..sort();

  @override
  Future<int> deleteReadingsOlderThan(int cutoffMs) async {
    final before = readings.length;
    readings.removeWhere((r) => r.timestampMs < cutoffMs);
    return before - readings.length;
  }

  @override
  Future<int> deleteReadingsForNode(String nodeId) async {
    final before = readings.length;
    readings.removeWhere((r) => r.nodeId == nodeId);
    return before - readings.length;
  }

  @override
  Future<int> clearAllReadings() async {
    final before = readings.length;
    readings.clear();
    return before;
  }

  @override
  Future<void> close() async {}
}

const String _nodeJsonA = '''
{
  "nodes": {
    "N1": {
      "sensors": {
        "s1": [{"unit": "", "type": 106, "raw": 2150, "value": 21.5}]
      },
      "age_s": 1,
      "seq": 1,
      "rssi_dbm": -79.5,
      "updated_at": 100,
      "vbat_v": 4.0,
      "snr_db": 12,
      "node_id": "N1"
    }
  }
}
''';

void main() {
  late StorageService storage;
  late _InMemoryHistoryStore store;
  late HistoryService history;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
    store = _InMemoryHistoryStore();
    history = HistoryService(store);
  });

  group('syncAllGateways', () {
    test('returns 0 without HTTP calls when no gateways exist', () async {
      var called = false;
      final apiClient = ApiClient(
        client: MockClient((_) async {
          called = true;
          return http.Response(_nodeJsonA, 200);
        }),
      );

      final result = await syncAllGateways(
        storageService: storage,
        apiClient: apiClient,
        historyService: history,
      );

      expect(called, isFalse);
      expect(result.gatewayCount, 0);
      expect(result.savedCount, 0);
      expect(result.failedCount, 0);
      expect(result.allFailed, isFalse);
    });

    test('saves readings from healthy gateways and skips duplicates', () async {
      await storage.saveGateways(const <GatewayConfig>[
        GatewayConfig(id: 'gw-1', name: 'Home', ip: '192.168.1.10'),
        GatewayConfig(id: 'gw-2', name: 'Garage', ip: '192.168.1.20'),
      ]);
      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.host == '192.168.1.20') {
            return http.Response('offline', 503);
          }
          return http.Response(_nodeJsonA, 200);
        }),
      );

      final first = await syncAllGateways(
        storageService: storage,
        apiClient: apiClient,
        historyService: history,
      );
      final second = await syncAllGateways(
        storageService: storage,
        apiClient: apiClient,
        historyService: history,
      );

      expect(first.gatewayCount, 2);
      expect(first.savedCount, 1);
      expect(first.failedCount, 1);
      expect(first.allFailed, isFalse);
      expect(first.syncedNodes.map((n) => n.nodeId), <String>['N1']);
      expect(second.savedCount, 0);
      expect(store.readings, hasLength(1));
      expect(store.readings.first.gatewayId, 'gw-1');
      expect(store.readings.first.unit, '°C');
    });

    test('reports allFailed when every gateway returns an error', () async {
      await storage.saveGateways(const <GatewayConfig>[
        GatewayConfig(id: 'gw-1', name: 'Home', ip: '192.168.1.10'),
      ]);
      final apiClient = ApiClient(
        client: MockClient((_) async => http.Response('down', 503)),
      );

      final result = await syncAllGateways(
        storageService: storage,
        apiClient: apiClient,
        historyService: history,
      );

      expect(result.allFailed, isTrue);
      expect(result.failedCount, 1);
      expect(result.savedCount, 0);
      expect(result.firstError, contains('503'));
    });
  });

  group('StorageService background sync preference', () {
    test('defaults to true and persists updates', () async {
      expect(storage.isBackgroundSyncEnabled(), isTrue);

      await storage.setBackgroundSyncEnabled(false);
      final reopened = await StorageService.create();
      expect(reopened.isBackgroundSyncEnabled(), isFalse);
    });
  });
}
