import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/l10n/app_localizations.dart';
import 'package:sensor_reader/screens/settings_screen.dart';
import 'package:sensor_reader/services/battery_settings_service.dart';
import 'package:sensor_reader/services/storage_service.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
  });

  Widget buildScreen(TargetPlatform platform) {
    return MaterialApp(
      theme: ThemeData(platform: platform, useMaterial3: true),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SettingsScreen(
        storageService: storage,
        themeMode: ThemeMode.system,
        refreshIntervalSeconds: 5,
        onThemeModeChanged: (_) {},
        onAutoRefreshChanged: (_) {},
        onRefreshIntervalChanged: (_) {},
        onLocaleChanged: (_) {},
      ),
    );
  }

  testWidgets(
      'shows Open battery settings button on Android and invokes channel',
      (tester) async {
    var invokedMethod = '';
    const channel = MethodChannel('sensor_reader/platform');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      invokedMethod = call.method;
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(buildScreen(TargetPlatform.android));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Open battery settings'),
      200,
    );
    expect(find.text('Open battery settings'), findsOneWidget);

    await tester.tap(find.text('Open battery settings'));
    await tester.pumpAndSettle();
    expect(
      invokedMethod,
      BatterySettingsService.openBatteryOptimizationMethod,
    );
  });

  testWidgets('hides Open battery settings button on iOS', (tester) async {
    await tester.pumpWidget(buildScreen(TargetPlatform.iOS));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining('disable battery optimization'),
      200,
    );
    expect(find.text('Open battery settings'), findsNothing);
  });

  testWidgets('toggles Keep screen awake switch via callback', (tester) async {
    bool? toggledTo;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(
          storageService: storage,
          themeMode: ThemeMode.system,
          refreshIntervalSeconds: 5,
          keepScreenAwake: false,
          onThemeModeChanged: (_) {},
          onAutoRefreshChanged: (_) {},
          onKeepScreenAwakeChanged: (value) => toggledTo = value,
          onRefreshIntervalChanged: (_) {},
          onLocaleChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final toggle = find.widgetWithText(SwitchListTile, 'Keep screen awake');
    await tester.scrollUntilVisible(toggle, 200);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(toggledTo, isTrue);
  });
}
