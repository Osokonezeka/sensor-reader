import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/models/alert_rule.dart';
import 'package:sensor_reader/models/gateway_config.dart';
import 'package:sensor_reader/services/backup_service.dart';
import 'package:sensor_reader/services/storage_service.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
  });

  group('backup JSON round-trip', () {
    test('exports and restores full configuration accurately', () async {
      await storage.saveGateways(const <GatewayConfig>[
        GatewayConfig(id: 'gw-1', name: 'Home', ip: '192.168.1.10', port: 80),
        GatewayConfig(
          id: 'gw-2',
          name: 'Garage',
          ip: '192.168.1.20',
          port: 8080,
        ),
      ]);
      await storage.setNodeAlias('N1', 'Boiler');
      await storage.saveAlertRule(
        NodeAlertRule(
          nodeId: 'N1',
          lowBatteryPercent: 25,
          inactivityMinutes: 30,
          sensors: <String, SensorThreshold>{
            NodeAlertRule.sensorKey('s1', 101):
                const SensorThreshold(min: 40, max: 80),
          },
        ),
      );
      await storage.saveNodeOrder(<String>['N2', 'N1']);
      await storage.saveLockedNodeIds(<String>{'N1'});
      await storage.saveThemeMode(ThemeMode.dark);
      await storage.saveLocale(const Locale('pl'));
      await storage.saveRefreshIntervalSeconds(10);
      await storage.setAutoRefreshEnabled(false);
      await storage.saveRetentionDays(90);

      final exported = encodeBackupJson(buildBackupData(storage));
      final parsed = parseBackupJson(exported);

      expect(parsed.version, backupSchemaVersion);
      expect(parsed.gateways, hasLength(2));
      expect(parsed.nodeAliases['N1'], 'Boiler');
      expect(parsed.alertRules['N1']!.inactivityMinutes, 30);
      expect(parsed.nodeOrder, <String>['N2', 'N1']);
      expect(parsed.lockedNodeIds, <String>{'N1'});
      expect(parsed.themeMode, ThemeMode.dark);
      expect(parsed.locale, const Locale('pl'));
      expect(parsed.refreshIntervalSeconds, 10);
      expect(parsed.autoRefreshEnabled, isFalse);
      expect(parsed.retentionDays, 90);

      // Restore into a fresh empty StorageService with pre-existing leftover rule.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final target = await StorageService.create();
      await target.saveAlertRule(
        const NodeAlertRule(nodeId: 'OLD', lowBatteryPercent: 10),
      );

      await applyBackupData(target, parsed);

      expect(
          target.loadGateways().map((g) => g.name), <String>['Home', 'Garage']);
      expect(target.loadNodeAliases()['N1'], 'Boiler');
      expect(target.loadAlertRules().keys, <String>['N1']);
      expect(target.loadNodeOrder(), <String>['N2', 'N1']);
      expect(target.loadLockedNodeIds(), <String>{'N1'});
      expect(target.loadThemeMode(), ThemeMode.dark);
      expect(target.loadLocale(), const Locale('pl'));
      expect(target.loadRefreshIntervalSeconds(), 10);
      expect(target.isAutoRefreshEnabled(), isFalse);
      expect(target.loadRetentionDays(), 90);
    });
  });

  group('parseBackupJson validation', () {
    test('rejects invalid JSON and unsupported versions', () {
      expect(() => parseBackupJson('{not json'), throwsFormatException);
      expect(() => parseBackupJson('[]'), throwsFormatException);
      expect(() => parseBackupJson('{"version": 99}'), throwsFormatException);
    });

    test('rejects invalid gateway IP/port and invalid preferences', () {
      const badIp = '''
{
  "version": 1,
  "gateways": [{"id": "g1", "name": "Bad", "ip": "999.1.1.1", "port": 80}],
  "node_aliases": {},
  "alert_rules": {},
  "node_order": [],
  "locked_node_ids": [],
  "preferences": {"theme_mode": "system", "locale_code": null, "refresh_interval_seconds": 5}
}
''';
      expect(() => parseBackupJson(badIp), throwsFormatException);

      const badInterval = '''
{
  "version": 1,
  "gateways": [],
  "node_aliases": {},
  "alert_rules": {},
  "node_order": [],
  "locked_node_ids": [],
  "preferences": {"theme_mode": "dark", "locale_code": "en", "refresh_interval_seconds": 42}
}
''';
      expect(() => parseBackupJson(badInterval), throwsFormatException);

      const badLocale = '''
{
  "version": 1,
  "gateways": [],
  "node_aliases": {},
  "alert_rules": {},
  "node_order": [],
  "locked_node_ids": [],
  "preferences": {"theme_mode": "dark", "locale_code": "xx", "refresh_interval_seconds": 5}
}
''';
      expect(() => parseBackupJson(badLocale), throwsFormatException);
    });
  });
}
