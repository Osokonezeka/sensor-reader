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
import 'package:sensor_reader/models/node_health.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/screens/node_detail_screen.dart';
import 'package:sensor_reader/services/api_client.dart';
import 'package:sensor_reader/services/history_service.dart';
import 'package:sensor_reader/services/storage_service.dart';
import 'package:sensor_reader/widgets/health_colors.dart';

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

  testWidgets('displays custom alias, updates on edit, and clears to node_id', (
    tester,
  ) async {
    await storage.setNodeAlias('G0zwXV', 'Greenhouse');

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NodeDetailScreen(
          gateway: gateway,
          initialNode: node,
          storageService: storage,
          apiClient: apiClient,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Greenhouse'), findsOneWidget);
    expect(find.text('RSSI'), findsNothing);

    await tester.scrollUntilVisible(find.text('Technical details'), 200);
    await tester.tap(find.text('Technical details'));
    await tester.pumpAndSettle();

    expect(find.text('Greenhouse'), findsNWidgets(2));
    expect(find.text('G0zwXV'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit alias'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Garden');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Garden'), findsNWidgets(2));
    expect(storage.loadNodeAliases()['G0zwXV'], 'Garden');

    await tester.tap(find.byTooltip('Edit alias'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(find.text('Garden'), findsNothing);
    expect(find.text('G0zwXV'), findsNWidgets(3));
    expect(storage.loadNodeAliases().containsKey('G0zwXV'), isFalse);
  });

  testWidgets('orders live readings, history, and collapsed technical details',
      (tester) async {
    const detailedNode = Node(
      nodeId: 'U1',
      ageS: 4,
      seq: 7,
      rssiDbm: -71.5,
      updatedAt: 31041,
      vbatV: 4.0,
      snrDb: 12.0,
      sensors: <String, List<SensorReading>>{
        's1': <SensorReading>[
          SensorReading(unit: '', type: 106, raw: 2150, value: 21.5),
        ],
      },
    );
    final history =
        HistoryService(_RecordingHistoryStore(<HistoricalReading>[]));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NodeDetailScreen(
          gateway: gateway,
          initialNode: detailedNode,
          storageService: storage,
          apiClient: apiClient,
          historyService: history,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final liveY = tester.getTopLeft(find.text('21.5 °C')).dy;
    final historyY = tester.getTopLeft(find.text('History')).dy;
    final detailsY = tester.getTopLeft(find.text('Technical details')).dy;
    expect(liveY, lessThan(historyY));
    expect(historyY, lessThan(detailsY));

    expect(find.text('8h 37m'), findsNothing);
    await tester.scrollUntilVisible(find.text('Technical details'), 200);
    await tester.tap(find.text('Technical details'));
    await tester.pumpAndSettle();

    expect(find.text('8h 37m'), findsOneWidget);
    expect(find.text('-71.5 dBm'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('color-codes battery row for high, medium, and low voltage', (
    tester,
  ) async {
    final cases = <(double, Color)>[
      (4.1, batteryColorFor(BatteryLevel.high, isDark: false)),
      (3.75, batteryColorFor(BatteryLevel.medium, isDark: false)),
      (3.55, batteryColorFor(BatteryLevel.low, isDark: false)),
    ];

    for (final testCase in cases) {
      final testNode = Node(
        nodeId: 'B1',
        ageS: 1,
        seq: 1,
        rssiDbm: -70,
        updatedAt: 1,
        vbatV: testCase.$1,
        snrDb: 12.0,
        sensors: const <String, List<SensorReading>>{},
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.light, useMaterial3: true),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NodeDetailScreen(
            gateway: gateway,
            initialNode: testNode,
            storageService: storage,
            apiClient: apiClient,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pct = testNode.batteryPercent.round();
      final label = '${testNode.vbatV.toStringAsFixed(2)} V ($pct%)';
      final textWidget = tester.widget<Text>(find.text(label));
      expect(textWidget.style?.color, testCase.$2, reason: label);
    }
  });

  testWidgets('shows snackbar when exporting CSV with no history data', (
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

    await tester.tap(find.byTooltip('Export CSV'));
    await tester.pumpAndSettle();

    expect(
      find.text('No historical data to export for this range.'),
      findsOneWidget,
    );
  });
}
