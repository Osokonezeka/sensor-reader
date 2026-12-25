import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/l10n/app_localizations.dart';
import 'package:sensor_reader/models/gateway_config.dart';
import 'package:sensor_reader/models/historical_reading.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/screens/node_detail_screen.dart';
import 'package:sensor_reader/services/api_client.dart';
import 'package:sensor_reader/services/history_service.dart';
import 'package:sensor_reader/services/storage_service.dart';

class _RecordingHistoryStore implements HistoryStore {
  final List<HistoricalReading> readings;
  final List<int> queriedSinceMs = <int>[];

  _RecordingHistoryStore(this.readings);

  @override
  Future<Map<String, Object?>?> getSyncState(
    String gatewayId,
    String nodeId,
  ) async {
    return null;
  }

  @override
  Future<void> upsertSyncState({
    required String gatewayId,
    required String nodeId,
    required int updatedAt,
    required int seq,
  }) async {}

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
    queriedSinceMs.add(sinceMs);
    return readings.where((r) {
      return r.nodeId == nodeId &&
          r.sensorId == sensorId &&
          r.type == type &&
          r.timestampMs >= sinceMs;
    }).toList()
      ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
  }

  @override
  Future<void> close() async {}
}

void main() {
  const gateway = GatewayConfig(
    id: 'gw-1',
    name: 'Home',
    ip: '192.168.1.10',
  );
  const node = Node(
    nodeId: 'G0zwXV',
    ageS: 1,
    seq: 1,
    rssiDbm: -75,
    updatedAt: 100,
    vbatV: 4.0,
    snrDb: 12.0,
    sensors: <String, List<SensorReading>>{
      's1': <SensorReading>[
        SensorReading(unit: '', type: 106, raw: 2100, value: 21.0),
      ],
    },
  );

  late StorageService storage;
  late ApiClient apiClient;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
    apiClient = ApiClient(
      client: MockClient((_) async => http.Response('{}', 200)),
    );
  });

  testWidgets('switches between 1D, 3D, 7D, and 30D history ranges', (
    tester,
  ) async {
    final now = DateTime.now().toUtc();
    final readings = <HistoricalReading>[
      HistoricalReading(
        gatewayId: 'gw-1',
        nodeId: 'G0zwXV',
        sensorId: 's1',
        type: 106,
        value: 10.0,
        unit: '°C',
        timestampMs:
            now.subtract(const Duration(days: 20)).millisecondsSinceEpoch,
      ),
      HistoricalReading(
        gatewayId: 'gw-1',
        nodeId: 'G0zwXV',
        sensorId: 's1',
        type: 106,
        value: 15.0,
        unit: '°C',
        timestampMs:
            now.subtract(const Duration(days: 5)).millisecondsSinceEpoch,
      ),
      HistoricalReading(
        gatewayId: 'gw-1',
        nodeId: 'G0zwXV',
        sensorId: 's1',
        type: 106,
        value: 20.0,
        unit: '°C',
        timestampMs:
            now.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
      ),
      HistoricalReading(
        gatewayId: 'gw-1',
        nodeId: 'G0zwXV',
        sensorId: 's1',
        type: 106,
        value: 25.0,
        unit: '°C',
        timestampMs:
            now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
      ),
    ];
    final store = _RecordingHistoryStore(readings);
    final history = HistoryService(store);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NodeDetailScreen(
          gateway: gateway,
          initialNode: node,
          storageService: storage,
          apiClient: apiClient,
          historyService: history,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('1D'), 200);
    await tester.pumpAndSettle();

    expect(find.text('1D'), findsOneWidget);
    expect(find.text('3D'), findsOneWidget);
    expect(find.text('7D'), findsOneWidget);
    expect(find.text('30D'), findsOneWidget);
    // Only 1 reading in the last 1 day -> empty chart state.
    await tester.scrollUntilVisible(find.text('Not enough data yet'), 200);
    expect(find.text('Not enough data yet'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('3D'), -200);
    await tester.tap(find.text('3D'));
    await tester.pumpAndSettle();
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('20 °C'), findsWidgets);
    expect(find.text('25 °C'), findsWidgets);

    await tester.tap(find.text('7D'));
    await tester.pumpAndSettle();
    expect(find.text('15 °C'), findsWidgets);
    expect(find.text('25 °C'), findsWidgets);

    await tester.tap(find.text('30D'));
    await tester.pumpAndSettle();
    expect(find.text('10 °C'), findsWidgets);
    expect(find.text('25 °C'), findsWidgets);
    expect(store.queriedSinceMs, hasLength(4));
  });

  testWidgets('renders empty chart state when no history exists', (
    tester,
  ) async {
    final store = _RecordingHistoryStore(<HistoricalReading>[]);
    final history = HistoryService(store);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NodeDetailScreen(
          gateway: gateway,
          initialNode: node,
          storageService: storage,
          apiClient: apiClient,
          historyService: history,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Not enough data yet'), 200);
    expect(find.text('Not enough data yet'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });
}
