import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/main.dart';
import 'package:sensor_reader/services/storage_service.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
  });

  testWidgets('switches between Home, Gateways, and Settings tabs', (
    tester,
  ) async {
    await tester.pumpWidget(SensorReaderApp(storageService: storage));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Gateways'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip('Gateways'),
      ),
      findsNothing,
    );
    expect(find.text('No gateways configured yet.'), findsOneWidget);

    await tester.tap(find.text('Gateways'));
    await tester.pumpAndSettle();
    expect(
      find.text('No gateways added yet. Tap + to add a gateway.'),
      findsOneWidget,
    );
    expect(find.text('Background sync (~15 min)'), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Auto-refresh while open'), findsOneWidget);
    expect(find.text('5s'), findsOneWidget);
    expect(find.text('10s'), findsOneWidget);
    expect(find.text('30s'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Background sync (~15 min)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Background sync (~15 min)'), findsOneWidget);
    expect(find.text('Last background sync: Never'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('disable battery optimization'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('disable battery optimization'),
      findsOneWidget,
    );

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('No gateways configured yet.'), findsOneWidget);
  });

  testWidgets('updates and persists theme mode and refresh interval', (
    tester,
  ) async {
    await tester.pumpWidget(SensorReaderApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('30s'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30s'));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(storage.loadThemeMode(), ThemeMode.dark);
    expect(storage.loadRefreshIntervalSeconds(), 30);
  });

  testWidgets('switches visible labels between English and Polish', (
    tester,
  ) async {
    await tester.pumpWidget(SensorReaderApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('🌐 System default'), findsOneWidget);

    final appearanceButton = tester.widget<SegmentedButton<ThemeMode>>(
      find.byType(SegmentedButton<ThemeMode>),
    );
    expect(appearanceButton.showSelectedIcon, isFalse);

    await tester.tap(find.text('🌐 System default'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('🇬🇧 English'), findsOneWidget);
    expect(find.text('🇵🇱 Polski'), findsOneWidget);

    await tester.tap(find.text('🇵🇱 Polski'));
    await tester.pumpAndSettle();
    expect(find.text('Wygląd'), findsOneWidget);
    expect(find.text('Język'), findsOneWidget);
    expect(find.text('Główna'), findsOneWidget);
    expect(find.text('Bramki'), findsOneWidget);
    expect(find.text('Ustawienia'), findsWidgets);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(storage.loadLocale(), const Locale('pl'));

    await tester.tap(find.text('🇵🇱 Polski'));
    await tester.pumpAndSettle();
    expect(find.text('🌐 Systemowy'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('🇬🇧 English'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Gateways'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(storage.loadLocale(), const Locale('en'));
  });

  testWidgets('toggles auto-refresh while open from Settings', (
    tester,
  ) async {
    await tester.pumpWidget(SensorReaderApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    final toggleFinder = find.widgetWithText(
      SwitchListTile,
      'Auto-refresh while open',
    );
    expect(toggleFinder, findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggleFinder).value, isTrue);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(toggleFinder).value, isFalse);
    expect(storage.isAutoRefreshEnabled(), isFalse);

    final intervalButton = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(intervalButton.onSelectionChanged, isNull);
  });
}
