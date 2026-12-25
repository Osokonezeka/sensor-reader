import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/l10n/app_localizations.dart';
import 'package:sensor_reader/models/gateway_config.dart';
import 'package:sensor_reader/screens/home_screen.dart';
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

  testWidgets('toggles auto-refresh pause and resume in AppBar', (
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
        home: HomeScreen(storageService: storage, apiClient: apiClient),
      ),
    );
    await tester.pumpAndSettle();
    expect(requestCount, 1);
    expect(find.textContaining('Last updated:'), findsOneWidget);

    await tester.pump(HomeScreen.defaultRefreshInterval);
    await tester.pumpAndSettle();
    expect(requestCount, 2);

    // Pause auto-refresh.
    await tester.tap(find.byTooltip('Pause auto-refresh'));
    await tester.pump();
    expect(find.byTooltip('Resume auto-refresh'), findsOneWidget);

    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(requestCount, 2);

    // Resume auto-refresh.
    await tester.tap(find.byTooltip('Resume auto-refresh'));
    await tester.pump();
    await tester.pump(HomeScreen.defaultRefreshInterval);
    await tester.pumpAndSettle();
    expect(requestCount, 3);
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
}
