import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/models/alert_rule.dart';
import 'package:sensor_reader/models/gateway_config.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/services/storage_service.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
  });

  group('StorageService gateways', () {
    test('returns empty list when no gateways are saved', () {
      expect(storage.loadGateways(), isEmpty);
    });

    test('saves and loads multiple named gateways', () async {
      const home = GatewayConfig(
        id: 'gw-1',
        name: 'Home',
        ip: '192.168.1.10',
        port: 80,
      );
      const garage = GatewayConfig(
        id: 'gw-2',
        name: 'Garage',
        ip: '192.168.1.20',
        port: 8080,
      );

      await storage.saveGateways(<GatewayConfig>[home, garage]);
      final loaded = storage.loadGateways();

      expect(loaded, hasLength(2));
      expect(loaded[0].id, 'gw-1');
      expect(loaded[0].name, 'Home');
      expect(loaded[0].ip, '192.168.1.10');
      expect(loaded[0].port, 80);
      expect(loaded[1].id, 'gw-2');
      expect(loaded[1].name, 'Garage');
      expect(loaded[1].ip, '192.168.1.20');
      expect(loaded[1].port, 8080);
    });

    test('upserts new and existing gateways by id', () async {
      const initial = GatewayConfig(
        id: 'gw-1',
        name: 'Old Name',
        ip: '192.168.1.10',
      );
      const updated = GatewayConfig(
        id: 'gw-1',
        name: 'New Name',
        ip: '192.168.1.11',
        port: 8081,
      );
      const second = GatewayConfig(
        id: 'gw-2',
        name: 'Office',
        ip: '10.0.0.5',
      );

      await storage.upsertGateway(initial);
      await storage.upsertGateway(second);
      await storage.upsertGateway(updated);

      final loaded = storage.loadGateways();
      expect(loaded, hasLength(2));
      expect(loaded[0].name, 'New Name');
      expect(loaded[0].ip, '192.168.1.11');
      expect(loaded[0].port, 8081);
      expect(loaded[1].id, 'gw-2');
    });

    test('deletes only the specified gateway', () async {
      const first = GatewayConfig(
        id: 'gw-1',
        name: 'Home',
        ip: '192.168.1.10',
      );
      const second = GatewayConfig(
        id: 'gw-2',
        name: 'Cabin',
        ip: '192.168.1.25',
      );

      await storage.saveGateways(<GatewayConfig>[first, second]);
      await storage.deleteGateway('gw-1');

      final loaded = storage.loadGateways();
      expect(loaded, hasLength(1));
      expect(loaded.first.id, 'gw-2');
      expect(loaded.first.name, 'Cabin');
    });

    test('returns empty list for corrupted gateways JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.gatewaysKey: '{not valid json',
      });
      storage = await StorageService.create();

      expect(storage.loadGateways(), isEmpty);
    });
  });

  group('StorageService node aliases', () {
    test('saves, updates, and removes custom node aliases', () async {
      await storage.setNodeAlias('G0zwXV', 'Greenhouse');
      await storage.setNodeAlias('A1b2C3', 'Basement');
      expect(storage.loadNodeAliases(), <String, String>{
        'G0zwXV': 'Greenhouse',
        'A1b2C3': 'Basement',
      });

      await storage.setNodeAlias('G0zwXV', '  Garden  ');
      expect(storage.loadNodeAliases()['G0zwXV'], 'Garden');

      await storage.setNodeAlias('A1b2C3', '   ');
      expect(storage.loadNodeAliases().containsKey('A1b2C3'), isFalse);

      await storage.removeNodeAlias('G0zwXV');
      expect(storage.loadNodeAliases(), isEmpty);
    });

    test('persists aliases across new StorageService instances', () async {
      await storage.setNodeAlias('G0zwXV', 'Attic');
      final reopened = await StorageService.create();

      expect(reopened.loadNodeAliases(), <String, String>{'G0zwXV': 'Attic'});
    });

    test('returns empty map for corrupted aliases JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.nodeAliasesKey: '["not", "a", "map"]',
      });
      storage = await StorageService.create();

      expect(storage.loadNodeAliases(), isEmpty);
    });
  });

  group('StorageService theme and refresh interval', () {
    test('defaults theme mode to system and persists changes', () async {
      expect(storage.loadThemeMode(), ThemeMode.system);

      await storage.saveThemeMode(ThemeMode.dark);
      var reopened = await StorageService.create();
      expect(reopened.loadThemeMode(), ThemeMode.dark);

      await reopened.saveThemeMode(ThemeMode.light);
      reopened = await StorageService.create();
      expect(reopened.loadThemeMode(), ThemeMode.light);
    });

    test('falls back to system theme on unknown stored value', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.themeModeKey: 'sepia',
      });
      storage = await StorageService.create();

      expect(storage.loadThemeMode(), ThemeMode.system);
    });

    test('defaults refresh interval to 5s and persists valid values', () async {
      expect(storage.loadRefreshIntervalSeconds(), 5);

      await storage.saveRefreshIntervalSeconds(10);
      var reopened = await StorageService.create();
      expect(reopened.loadRefreshIntervalSeconds(), 10);

      await reopened.saveRefreshIntervalSeconds(30);
      reopened = await StorageService.create();
      expect(reopened.loadRefreshIntervalSeconds(), 30);
    });

    test('falls back to 5s on invalid stored interval and rejects bad saves',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.refreshIntervalSecondsKey: 99,
      });
      storage = await StorageService.create();
      expect(storage.loadRefreshIntervalSeconds(), 5);

      expect(
        () => storage.saveRefreshIntervalSeconds(15),
        throwsArgumentError,
      );
    });

    test('defaults locale to null and persists en/pl changes', () async {
      expect(storage.loadLocale(), isNull);

      await storage.saveLocale(const Locale('pl'));
      var reopened = await StorageService.create();
      expect(reopened.loadLocale(), const Locale('pl'));

      await reopened.saveLocale(const Locale('en'));
      reopened = await StorageService.create();
      expect(reopened.loadLocale(), const Locale('en'));

      await reopened.saveLocale(null);
      reopened = await StorageService.create();
      expect(reopened.loadLocale(), isNull);
    });

    test('falls back to null on unknown locale and rejects unsupported saves',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.localeCodeKey: 'xx',
      });
      storage = await StorageService.create();
      expect(storage.loadLocale(), isNull);

      expect(
        () => storage.saveLocale(const Locale('de')),
        throwsArgumentError,
      );
    });

    test('persists and restores background sync status', () async {
      expect(storage.loadBackgroundSyncStatus(), isNull);

      const okStatus = BackgroundSyncStatus(
        timestampMs: 1735084800000,
        isSuccess: true,
        savedCount: 3,
      );
      await storage.saveBackgroundSyncStatus(okStatus);
      var reopened = await StorageService.create();
      final loadedOk = reopened.loadBackgroundSyncStatus()!;
      expect(loadedOk.timestampMs, 1735084800000);
      expect(loadedOk.isSuccess, isTrue);
      expect(loadedOk.savedCount, 3);
      expect(loadedOk.errorMessage, isNull);

      const errStatus = BackgroundSyncStatus(
        timestampMs: 1735085700000,
        isSuccess: false,
        savedCount: 0,
        errorMessage: 'Connection timed out',
      );
      await reopened.saveBackgroundSyncStatus(errStatus);
      reopened = await StorageService.create();
      final loadedErr = reopened.loadBackgroundSyncStatus()!;
      expect(loadedErr.isSuccess, isFalse);
      expect(loadedErr.errorMessage, 'Connection timed out');
    });

    test('returns null for corrupted background sync status JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.backgroundSyncStatusKey: '{broken',
      });
      storage = await StorageService.create();

      expect(storage.loadBackgroundSyncStatus(), isNull);
    });
  });

  group('StorageService alert rules and cooldowns', () {
    test('saves, loads, updates, and removes alert rules', () async {
      expect(storage.loadAlertRules(), isEmpty);
      expect(storage.loadAlertRule('N1'), isNull);

      final key = NodeAlertRule.sensorKey('s1', 101);
      final rule = NodeAlertRule(
        nodeId: 'N1',
        lowBatteryPercent: 20,
        sensors: <String, SensorThreshold>{
          key: const SensorThreshold(min: 40, max: 80),
        },
      );
      await storage.saveAlertRule(rule);

      var reopened = await StorageService.create();
      final loaded = reopened.loadAlertRule('N1')!;
      expect(loaded.lowBatteryPercent, 20);
      expect(loaded.sensors[key]!.min, 40);
      expect(loaded.sensors[key]!.max, 80);

      // Saving an empty rule removes the entry.
      await reopened.saveAlertRule(const NodeAlertRule(nodeId: 'N1'));
      reopened = await StorageService.create();
      expect(reopened.loadAlertRule('N1'), isNull);
      expect(reopened.loadAlertRules(), isEmpty);

      await reopened.saveAlertRule(rule);
      await reopened.removeAlertRule('N1');
      reopened = await StorageService.create();
      expect(reopened.loadAlertRule('N1'), isNull);
    });

    test('returns empty map for corrupted alert rules JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.alertRulesKey: '{broken',
      });
      storage = await StorageService.create();

      expect(storage.loadAlertRules(), isEmpty);
    });

    test('saves and loads alert cooldown timestamps', () async {
      expect(storage.loadAlertCooldowns(), isEmpty);

      final cooldowns = <String, int>{
        'N1::battery': 1735084800000,
        'N1::s1::101::max': 1735085700000,
      };
      await storage.saveAlertCooldowns(cooldowns);

      final reopened = await StorageService.create();
      expect(reopened.loadAlertCooldowns(), cooldowns);
    });

    test('returns empty map for corrupted alert cooldowns JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.alertCooldownsKey: 'not-a-map',
      });
      storage = await StorageService.create();

      expect(storage.loadAlertCooldowns(), isEmpty);
    });
  });

  group('StorageService auto-refresh and cached nodes', () {
    test('defaults auto-refresh to true and persists updates', () async {
      expect(storage.isAutoRefreshEnabled(), isTrue);

      await storage.setAutoRefreshEnabled(false);
      final reopened = await StorageService.create();
      expect(reopened.isAutoRefreshEnabled(), isFalse);
    });

    test('defaults keep screen awake to false and persists updates', () async {
      expect(storage.isKeepScreenAwakeEnabled(), isFalse);

      await storage.setKeepScreenAwakeEnabled(true);
      var reopened = await StorageService.create();
      expect(reopened.isKeepScreenAwakeEnabled(), isTrue);

      await reopened.setKeepScreenAwakeEnabled(false);
      reopened = await StorageService.create();
      expect(reopened.isKeepScreenAwakeEnabled(), isFalse);
    });

    test('saves, loads, and prunes cached gateway nodes', () async {
      expect(storage.loadCachedGatewayNodes(), isEmpty);

      const node = Node(
        nodeId: 'N1',
        ageS: 4,
        seq: 9,
        rssiDbm: -72.5,
        updatedAt: 500,
        vbatV: 3.9,
        snrDb: 11.5,
        sensors: <String, List<SensorReading>>{
          's1': <SensorReading>[
            SensorReading(unit: '°C', type: 101, raw: 2150, value: 21.5),
          ],
        },
      );
      final fetchedAt = DateTime.utc(2026, 1, 2, 12, 0);

      await storage.upsertCachedGatewayNodes(
        gatewayId: 'gw-1',
        nodes: const <String, Node>{'N1': node},
        fetchedAt: fetchedAt,
      );
      await storage.upsertCachedGatewayNodes(
        gatewayId: 'gw-2',
        nodes: const <String, Node>{'N1': node},
        fetchedAt: fetchedAt,
      );

      var reopened = await StorageService.create();
      final cache = reopened.loadCachedGatewayNodes();
      expect(cache.keys, containsAll(<String>['gw-1', 'gw-2']));
      final loadedNode = cache['gw-1']!.nodes['N1']!;
      expect(loadedNode.nodeId, 'N1');
      expect(loadedNode.rssiDbm, -72.5);
      expect(loadedNode.sensors['s1']!.single.value, 21.5);
      expect(
        cache['gw-1']!.fetchedAtMs,
        fetchedAt.millisecondsSinceEpoch,
      );

      await reopened.pruneCachedGatewayNodes(const <String>{'gw-1'});
      reopened = await StorageService.create();
      expect(reopened.loadCachedGatewayNodes().keys, <String>['gw-1']);
    });

    test('returns empty map for corrupted cached nodes JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.cachedNodesKey: '{broken',
      });
      storage = await StorageService.create();

      expect(storage.loadCachedGatewayNodes(), isEmpty);
    });
  });

  group('StorageService node order and lock state', () {
    test('persists and loads custom node order and locked node IDs', () async {
      expect(storage.loadNodeOrder(), isEmpty);
      expect(storage.loadLockedNodeIds(), isEmpty);

      await storage.saveNodeOrder(<String>['N2', 'N1', 'N3']);
      await storage.saveLockedNodeIds(<String>{'N1', 'N3'});

      final reopened = await StorageService.create();
      expect(reopened.loadNodeOrder(), <String>['N2', 'N1', 'N3']);
      expect(reopened.loadLockedNodeIds(), <String>{'N1', 'N3'});
    });

    test('returns empty collections for corrupted order/lock JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.nodeOrderKey: '{bad',
        StorageService.lockedNodeIdsKey: 'not-a-list',
      });
      storage = await StorageService.create();

      expect(storage.loadNodeOrder(), isEmpty);
      expect(storage.loadLockedNodeIds(), isEmpty);
    });
  });

  group('StorageService retention policy', () {
    test('defaults to Unlimited (0) and persists valid values', () async {
      expect(storage.loadRetentionDays(), 0);

      for (final days in <int>[30, 90, 365, 0]) {
        await storage.saveRetentionDays(days);
        final reopened = await StorageService.create();
        expect(reopened.loadRetentionDays(), days);
      }
    });

    test('falls back to 0 for invalid stored value and rejects invalid save',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.retentionDaysKey: 12,
      });
      storage = await StorageService.create();
      expect(storage.loadRetentionDays(), 0);
      expect(() => storage.saveRetentionDays(7), throwsArgumentError);
    });
  });
}
