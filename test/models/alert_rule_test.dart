import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/alert_rule.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';

Node _buildNode({
  String nodeId = 'N1',
  int ageS = 2,
  double vbatV = 4.0,
  double temp = 50.0,
  double humidity = 45.0,
}) {
  return Node(
    nodeId: nodeId,
    ageS: ageS,
    seq: 10,
    rssiDbm: -70,
    updatedAt: 1000,
    vbatV: vbatV,
    snrDb: 12,
    sensors: <String, List<SensorReading>>{
      's1': <SensorReading>[
        SensorReading(type: 101, raw: 0, value: temp, unit: '°C'),
        SensorReading(type: 102, raw: 0, value: humidity, unit: '%RH'),
      ],
    },
  );
}

void main() {
  group('NodeAlertRule serialization', () {
    test('round-trips JSON and ignores empty thresholds', () {
      final tempKey = NodeAlertRule.sensorKey('s1', 101);
      final humKey = NodeAlertRule.sensorKey('s1', 102);
      final rule = NodeAlertRule(
        nodeId: 'N1',
        lowBatteryPercent: 25,
        inactivityMinutes: 30,
        sensors: <String, SensorThreshold>{
          tempKey: const SensorThreshold(min: 40, max: 80),
          humKey: const SensorThreshold(),
        },
      );

      expect(rule.isEmpty, isFalse);

      final decoded = NodeAlertRule.fromJson(rule.toJson());
      expect(decoded.nodeId, 'N1');
      expect(decoded.lowBatteryPercent, 25);
      expect(decoded.inactivityMinutes, 30);
      expect(decoded.sensors.keys, <String>[tempKey]);
      expect(decoded.sensors[tempKey]!.min, 40);
      expect(decoded.sensors[tempKey]!.max, 80);
    });

    test('is not empty when only inactivityMinutes is configured', () {
      const rule = NodeAlertRule(nodeId: 'N1', inactivityMinutes: 15);
      expect(rule.isEmpty, isFalse);
    });

    test('reports isEmpty when no battery or sensor thresholds are set', () {
      const rule = NodeAlertRule(
        nodeId: 'N1',
        sensors: <String, SensorThreshold>{
          's1::101': SensorThreshold(),
        },
      );
      expect(rule.isEmpty, isTrue);
    });
  });

  group('evaluateNodeAlerts', () {
    final baseTime = DateTime.utc(2026, 1, 1, 12, 0);
    final tempKey = NodeAlertRule.sensorKey('s1', 101);
    final rule = NodeAlertRule(
      nodeId: 'N1',
      lowBatteryPercent: 20,
      sensors: <String, SensorThreshold>{
        tempKey: const SensorThreshold(min: 40, max: 80),
      },
    );

    test('triggers lowBattery strictly below threshold', () {
      // 3.5V -> 0%, 3.63V -> ~18.6% (< 20%)
      final lowAlerts = evaluateNodeAlerts(
        node: _buildNode(vbatV: 3.63),
        rule: rule,
        nodeDisplayName: 'Furnace',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(lowAlerts, hasLength(1));
      expect(lowAlerts.first.kind, AlertKind.lowBattery);
      expect(lowAlerts.first.nodeDisplayName, 'Furnace');
      expect(lowAlerts.first.thresholdValue, 20);

      // 3.64V -> exactly 20% (should not trigger)
      final atThresholdAlerts = evaluateNodeAlerts(
        node: _buildNode(vbatV: 3.64),
        rule: rule,
        nodeDisplayName: 'Furnace',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(atThresholdAlerts, isEmpty);
    });

    test('triggers sensor min strictly below and max strictly above', () {
      final atBounds = evaluateNodeAlerts(
        node: _buildNode(temp: 40),
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(atBounds, isEmpty);

      final atMax = evaluateNodeAlerts(
        node: _buildNode(temp: 80),
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(atMax, isEmpty);

      final belowMin = evaluateNodeAlerts(
        node: _buildNode(temp: 39.9),
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(belowMin, hasLength(1));
      expect(belowMin.first.kind, AlertKind.sensorBelowMin);
      expect(belowMin.first.actualValue, 39.9);
      expect(belowMin.first.thresholdValue, 40);
      expect(belowMin.first.unit, '°C');

      final aboveMax = evaluateNodeAlerts(
        node: _buildNode(temp: 80.1),
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(aboveMax, hasLength(1));
      expect(aboveMax.first.kind, AlertKind.sensorAboveMax);
      expect(aboveMax.first.actualValue, 80.1);
      expect(aboveMax.first.thresholdValue, 80);
    });

    test('suppresses repeated alerts during 30-minute cooldown window', () {
      final node = _buildNode(temp: 35);
      final first = evaluateNodeAlerts(
        node: node,
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(first, hasLength(1));

      final cooldowns = <String, int>{
        first.first.key: baseTime.millisecondsSinceEpoch,
      };

      final suppressed = evaluateNodeAlerts(
        node: node,
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: cooldowns,
        now: baseTime.add(const Duration(minutes: 29, seconds: 59)),
      );
      expect(suppressed, isEmpty);

      final afterCooldown = evaluateNodeAlerts(
        node: node,
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: cooldowns,
        now: baseTime.add(const Duration(minutes: 30)),
      );
      expect(afterCooldown, hasLength(1));
      expect(afterCooldown.first.key, first.first.key);
    });

    test('tracks cooldowns independently per alert key', () {
      final lastAlertMs = <String, int>{
        'N1::s1::101::min': baseTime.millisecondsSinceEpoch,
      };

      final alerts = evaluateNodeAlerts(
        node: _buildNode(vbatV: 3.55, temp: 35),
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: lastAlertMs,
        now: baseTime.add(const Duration(minutes: 5)),
      );
      expect(alerts, hasLength(1));
      expect(alerts.first.kind, AlertKind.lowBattery);

      final maxAlerts = evaluateNodeAlerts(
        node: _buildNode(vbatV: 4.0, temp: 85),
        rule: rule,
        nodeDisplayName: 'N1',
        lastAlertTimestampsMs: lastAlertMs,
        now: baseTime.add(const Duration(minutes: 5)),
      );
      expect(maxAlerts, hasLength(1));
      expect(maxAlerts.first.kind, AlertKind.sensorAboveMax);
    });

    test('triggers inactivity alert strictly above threshold with cooldown',
        () {
      const inactivityRule = NodeAlertRule(
        nodeId: 'N1',
        inactivityMinutes: 15,
      );

      // Exactly 15 minutes (900 s) -> does not trigger.
      final atLimit = evaluateNodeAlerts(
        node: _buildNode(ageS: 900),
        rule: inactivityRule,
        nodeDisplayName: 'Garage',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(atLimit, isEmpty);

      // 15m 1s (901 s) -> triggers.
      final triggered = evaluateNodeAlerts(
        node: _buildNode(ageS: 901),
        rule: inactivityRule,
        nodeDisplayName: 'Garage',
        lastAlertTimestampsMs: const <String, int>{},
        now: baseTime,
      );
      expect(triggered, hasLength(1));
      expect(triggered.first.kind, AlertKind.inactivity);
      expect(triggered.first.key, 'N1::inactivity');
      expect(triggered.first.thresholdValue, 15);

      // Suppressed during 30-minute cooldown.
      final cooldowns = <String, int>{
        triggered.first.key: baseTime.millisecondsSinceEpoch,
      };
      expect(
        evaluateNodeAlerts(
          node: _buildNode(ageS: 1800),
          rule: inactivityRule,
          nodeDisplayName: 'Garage',
          lastAlertTimestampsMs: cooldowns,
          now: baseTime.add(const Duration(minutes: 20)),
        ),
        isEmpty,
      );

      // Fires again after cooldown elapses.
      expect(
        evaluateNodeAlerts(
          node: _buildNode(ageS: 1800),
          rule: inactivityRule,
          nodeDisplayName: 'Garage',
          lastAlertTimestampsMs: cooldowns,
          now: baseTime.add(const Duration(minutes: 30)),
        ),
        hasLength(1),
      );
    });
  });
}
