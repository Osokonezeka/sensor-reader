import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sensor_reader/models/alert_rule.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/services/notification_service.dart';
import 'package:sensor_reader/services/storage_service.dart';

Node _node({required double temp, required double vbatV, int ageS = 2}) {
  return Node(
    nodeId: 'N1',
    ageS: ageS,
    seq: 1,
    rssiDbm: -65,
    updatedAt: 500,
    vbatV: vbatV,
    snrDb: 14,
    sensors: <String, List<SensorReading>>{
      's1': <SensorReading>[
        SensorReading(type: 101, raw: 0, value: temp, unit: '°C'),
      ],
    },
  );
}

void main() {
  late StorageService storage;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
    await storage.setNodeAlias('N1', 'Boiler');
    await storage.saveAlertRule(
      NodeAlertRule(
        nodeId: 'N1',
        lowBatteryPercent: 20,
        sensors: <String, SensorThreshold>{
          NodeAlertRule.sensorKey('s1', 101):
              const SensorThreshold(min: 40, max: 80),
        },
      ),
    );
  });

  test('sends localized EN alerts and persists cooldown timestamps', () async {
    await storage.saveLocale(const Locale('en'));
    final sent = <(String, String)>[];
    final start = DateTime.utc(2026, 1, 1, 10, 0);

    final firstCount = await evaluateAndNotifyNodes(
      storageService: storage,
      nodes: <Node>[_node(temp: 85.5, vbatV: 3.55)],
      now: start,
      onNotify: (alert, title, body) async {
        sent.add((title, body));
      },
    );

    expect(firstCount, 2);
    expect(sent.any((e) => e.$1.contains('Boiler') && e.$1.contains('battery')),
        isTrue);
    expect(sent.any((e) => e.$1.contains('Boiler') && e.$2.contains('85.5')),
        isTrue);
    expect(storage.loadAlertCooldowns(), hasLength(2));

    sent.clear();
    final secondCount = await evaluateAndNotifyNodes(
      storageService: storage,
      nodes: <Node>[_node(temp: 86, vbatV: 3.55)],
      now: start.add(const Duration(minutes: 10)),
      onNotify: (alert, title, body) async {
        sent.add((title, body));
      },
    );
    expect(secondCount, 0);
    expect(sent, isEmpty);

    final thirdCount = await evaluateAndNotifyNodes(
      storageService: storage,
      nodes: <Node>[_node(temp: 86, vbatV: 3.55)],
      now: start.add(const Duration(minutes: 31)),
      onNotify: (alert, title, body) async {
        sent.add((title, body));
      },
    );
    expect(thirdCount, 2);
  });

  test('formats alerts in Polish when locale is pl', () async {
    await storage.saveLocale(const Locale('pl'));
    final sent = <(String, String)>[];

    final count = await evaluateAndNotifyNodes(
      storageService: storage,
      nodes: <Node>[_node(temp: 32, vbatV: 4.0)],
      now: DateTime.utc(2026, 1, 1, 10, 0),
      onNotify: (alert, title, body) async {
        sent.add((title, body));
      },
    );

    expect(count, 1);
    expect(sent.single.$1, contains('Niski odczyt'));
    expect(sent.single.$1, contains('Boiler'));
    expect(sent.single.$2, contains('poniżej'));
    expect(sent.single.$2, contains('32'));
  });

  test('formats inactivity alerts in English and Polish', () async {
    await storage.saveAlertRule(
      const NodeAlertRule(nodeId: 'N1', inactivityMinutes: 30),
    );
    final sent = <(String, String)>[];

    await storage.saveLocale(const Locale('en'));
    final enCount = await evaluateAndNotifyNodes(
      storageService: storage,
      nodes: <Node>[_node(temp: 50, vbatV: 4.0, ageS: 2700)],
      now: DateTime.utc(2026, 1, 1, 10, 0),
      onNotify: (alert, title, body) async {
        sent.add((title, body));
      },
    );
    expect(enCount, 1);
    expect(sent.single.$1, 'No data: Boiler');
    expect(sent.single.$2, contains('45 min'));
    expect(sent.single.$2, contains('30 min'));

    sent.clear();
    await storage.saveLocale(const Locale('pl'));
    final plCount = await evaluateAndNotifyNodes(
      storageService: storage,
      nodes: <Node>[_node(temp: 50, vbatV: 4.0, ageS: 2700)],
      now: DateTime.utc(2026, 1, 1, 10, 31),
      onNotify: (alert, title, body) async {
        sent.add((title, body));
      },
    );
    expect(plCount, 1);
    expect(sent.single.$1, 'Brak danych: Boiler');
    expect(sent.single.$2, contains('45 min'));
    expect(sent.single.$2, contains('30 min'));
  });
}
