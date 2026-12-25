import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/l10n/app_localizations.dart';
import 'package:sensor_reader/models/gateway_config.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/screens/home_screen.dart';
import 'package:sensor_reader/screens/node_detail_screen.dart';
import 'package:sensor_reader/services/api_client.dart';
import 'package:sensor_reader/services/storage_service.dart';
import 'package:sensor_reader/widgets/node_card.dart';

const String _sampleNodesJson = '''
{
  "nodes": {
    "G0zwXV": {
      "sensors": {
        "jv11hk": [
          {"unit": "", "type": 106, "raw": 2150, "value": 21.5}
        ]
      },
      "age_s": 1,
      "seq": 1,
      "rssi_dbm": -75,
      "updated_at": 100,
      "vbat_v": 4.0,
      "snr_db": 12,
      "node_id": "G0zwXV"
    }
  }
}
''';

void main() {
  late StorageService storage;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
    await storage.saveGateways(const <GatewayConfig>[
      GatewayConfig(id: 'gw-1', name: 'Home', ip: '192.168.1.10'),
    ]);
  });

  testWidgets('hides pause/play in AppBar and respects autoRefreshEnabled', (
    tester,
  ) async {
    var requestCount = 0;
    final apiClient = ApiClient(
      client: MockClient((_) async {
        requestCount++;
        return http.Response(_sampleNodesJson, 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(
          storageService: storage,
          apiClient: apiClient,
          autoRefreshEnabled: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requestCount, 1);
    expect(find.byTooltip('Pause auto-refresh'), findsNothing);
    expect(find.byTooltip('Resume auto-refresh'), findsNothing);
    expect(find.textContaining('Last updated:'), findsOneWidget);

    await tester.pump(HomeScreen.defaultRefreshInterval);
    await tester.pumpAndSettle();
    expect(requestCount, 2);

    // Disable auto-refresh from parent (Settings).
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(
          storageService: storage,
          apiClient: apiClient,
          autoRefreshEnabled: false,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(requestCount, 2);
  });

  testWidgets('shows cached nodes as stale when offline and opens detail', (
    tester,
  ) async {
    const cachedNode = Node(
      nodeId: 'CACHED1',
      ageS: 2,
      seq: 3,
      rssiDbm: -70,
      updatedAt: 200,
      vbatV: 4.0,
      snrDb: 12,
      sensors: <String, List<SensorReading>>{
        's1': <SensorReading>[
          SensorReading(unit: '°C', type: 106, raw: 2200, value: 22.0),
        ],
      },
    );
    await storage.upsertCachedGatewayNodes(
      gatewayId: 'gw-1',
      nodes: const <String, Node>{'CACHED1': cachedNode},
      fetchedAt: DateTime.now().subtract(const Duration(minutes: 10)),
    );

    final apiClient = ApiClient(
      client: MockClient((_) async => http.Response('offline', 503)),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(storageService: storage, apiClient: apiClient),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CACHED1'), findsOneWidget);
    expect(find.textContaining('Stale •'), findsOneWidget);
    expect(
        find.text('No nodes loaded from configured gateways.'), findsNothing);

    final opacity = tester.widget<Opacity>(
      find
          .descendant(
            of: find.byType(NodeCard),
            matching: find.byType(Opacity),
          )
          .first,
    );
    expect(opacity.opacity, lessThan(1.0));

    await tester.tap(find.text('CACHED1'));
    await tester.pumpAndSettle();
    expect(find.byType(NodeDetailScreen), findsOneWidget);
    expect(find.text('22 °C'), findsOneWidget);
  });

  testWidgets('keeps existing nodes visible when background refresh fails', (
    tester,
  ) async {
    var shouldFail = false;
    final apiClient = ApiClient(
      client: MockClient((_) async {
        if (shouldFail) {
          return http.Response('error', 500);
        }
        return http.Response(_sampleNodesJson, 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(storageService: storage, apiClient: apiClient),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('G0zwXV'), findsOneWidget);

    shouldFail = true;
    await tester.pump(HomeScreen.defaultRefreshInterval);
    await tester.pumpAndSettle();

    expect(find.text('G0zwXV'), findsOneWidget);
    expect(find.textContaining('Offline'), findsOneWidget);
    expect(find.textContaining('Stale •'), findsOneWidget);
    expect(find.text('1s ago'), findsNothing);

    final opacity = tester.widget<Opacity>(
      find
          .descendant(
            of: find.byType(NodeCard),
            matching: find.byType(Opacity),
          )
          .first,
    );
    expect(opacity.opacity, lessThan(1.0));

    final retryButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Retry'),
    );
    final context = tester.element(find.byType(HomeScreen));
    expect(
      retryButton.style?.foregroundColor?.resolve(<WidgetState>{}),
      Theme.of(context).colorScheme.error,
    );
  });

  testWidgets('stops polling timer cleanly on dispose', (tester) async {
    var requestCount = 0;
    final apiClient = ApiClient(
      client: MockClient((_) async {
        requestCount++;
        return http.Response(_sampleNodesJson, 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(storageService: storage, apiClient: apiClient),
      ),
    );
    await tester.pumpAndSettle();
    expect(requestCount, 1);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump(const Duration(seconds: 30));
    expect(requestCount, 1);
  });

  testWidgets('pins node cards and preserves locked indices on reorder', (
    tester,
  ) async {
    const multiNodesJson = '''
{
  "nodes": {
    "A": {
      "sensors": {"s1": [{"unit": "°C", "type": 101, "raw": 0, "value": 20}]},
      "age_s": 1, "seq": 1, "rssi_dbm": -70, "updated_at": 10, "vbat_v": 4.0, "snr_db": 12, "node_id": "A"
    },
    "L": {
      "sensors": {"s1": [{"unit": "°C", "type": 101, "raw": 0, "value": 21}]},
      "age_s": 1, "seq": 1, "rssi_dbm": -70, "updated_at": 10, "vbat_v": 4.0, "snr_db": 12, "node_id": "L"
    },
    "B": {
      "sensors": {"s1": [{"unit": "°C", "type": 101, "raw": 0, "value": 22}]},
      "age_s": 1, "seq": 1, "rssi_dbm": -70, "updated_at": 10, "vbat_v": 4.0, "snr_db": 12, "node_id": "B"
    }
  }
}
''';
    final apiClient = ApiClient(
      client: MockClient((_) async => http.Response(multiNodesJson, 200)),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(storageService: storage, apiClient: apiClient),
      ),
    );
    await tester.pumpAndSettle();

    // Pin the middle card "L".
    final pinButtons = find.byTooltip('Pin card position');
    expect(pinButtons, findsNWidgets(3));
    await tester.tap(pinButtons.at(1));
    await tester.pumpAndSettle();

    expect(storage.loadLockedNodeIds(), <String>{'L'});
    expect(find.byTooltip('Unpin card position'), findsOneWidget);
    // Locked card has no ReorderableDelayedDragStartListener.
    expect(
      find.byType(ReorderableDelayedDragStartListener),
      findsNWidgets(2),
    );

    // Trigger reorder of "A" (0) past locked "L" (1) to index 2 (after "L").
    final listView = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    listView.onReorderItem!(0, 2);
    await tester.pumpAndSettle();

    expect(storage.loadNodeOrder(), <String>['B', 'L', 'A']);
  });
}
