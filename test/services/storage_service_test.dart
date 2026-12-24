import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/models/gateway_config.dart';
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
}
