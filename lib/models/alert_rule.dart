import 'node.dart';

const Duration defaultAlertCooldown = Duration(minutes: 30);

class SensorThreshold {
  final double? min;
  final double? max;

  const SensorThreshold({
    this.min,
    this.max,
  });

  bool get isEmpty => min == null && max == null;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (min != null) 'min': min,
      if (max != null) 'max': max,
    };
  }

  factory SensorThreshold.fromJson(Map<String, dynamic> json) {
    final rawMin = json['min'];
    final rawMax = json['max'];
    if (rawMin != null && rawMin is! num) {
      throw const FormatException('Sensor threshold "min" must be a number.');
    }
    if (rawMax != null && rawMax is! num) {
      throw const FormatException('Sensor threshold "max" must be a number.');
    }
    return SensorThreshold(
      min: rawMin is num ? rawMin.toDouble() : null,
      max: rawMax is num ? rawMax.toDouble() : null,
    );
  }
}

class NodeAlertRule {
  final String nodeId;
  final double? lowBatteryPercent;
  final int? inactivityMinutes;
  final Map<String, SensorThreshold> sensors;

  const NodeAlertRule({
    required this.nodeId,
    this.lowBatteryPercent,
    this.inactivityMinutes,
    this.sensors = const <String, SensorThreshold>{},
  });

  static String sensorKey(String sensorId, int type) => '$sensorId::$type';

  bool get isEmpty =>
      lowBatteryPercent == null &&
      inactivityMinutes == null &&
      sensors.values.every((threshold) => threshold.isEmpty);

  Map<String, dynamic> toJson() {
    final encodedSensors = <String, dynamic>{};
    sensors.forEach((key, threshold) {
      if (!threshold.isEmpty) {
        encodedSensors[key] = threshold.toJson();
      }
    });
    return <String, dynamic>{
      'node_id': nodeId,
      if (lowBatteryPercent != null) 'low_battery_percent': lowBatteryPercent,
      if (inactivityMinutes != null) 'inactivity_minutes': inactivityMinutes,
      'sensors': encodedSensors,
    };
  }

  factory NodeAlertRule.fromJson(Map<String, dynamic> json) {
    final nodeId = json['node_id'];
    if (nodeId is! String) {
      throw const FormatException('Alert rule "node_id" must be a string.');
    }
    final rawBattery = json['low_battery_percent'];
    if (rawBattery != null && rawBattery is! num) {
      throw const FormatException(
        'Alert rule "low_battery_percent" must be a number.',
      );
    }
    final rawInactivity = json['inactivity_minutes'];
    if (rawInactivity != null && rawInactivity is! num) {
      throw const FormatException(
        'Alert rule "inactivity_minutes" must be a number.',
      );
    }
    final rawSensors = json['sensors'];
    final sensors = <String, SensorThreshold>{};
    if (rawSensors is Map<String, dynamic>) {
      rawSensors.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          final threshold = SensorThreshold.fromJson(value);
          if (!threshold.isEmpty) {
            sensors[key] = threshold;
          }
        }
      });
    }
    return NodeAlertRule(
      nodeId: nodeId,
      lowBatteryPercent: rawBattery is num ? rawBattery.toDouble() : null,
      inactivityMinutes: rawInactivity is num ? rawInactivity.toInt() : null,
      sensors: sensors,
    );
  }
}

enum AlertKind {
  lowBattery,
  inactivity,
  sensorBelowMin,
  sensorAboveMax,
}

class TriggeredAlert {
  final String key;
  final AlertKind kind;
  final String nodeId;
  final String nodeDisplayName;
  final String? sensorId;
  final String? sensorName;
  final String? unit;
  final double actualValue;
  final double thresholdValue;

  const TriggeredAlert({
    required this.key,
    required this.kind,
    required this.nodeId,
    required this.nodeDisplayName,
    this.sensorId,
    this.sensorName,
    this.unit,
    required this.actualValue,
    required this.thresholdValue,
  });
}

List<TriggeredAlert> evaluateNodeAlerts({
  required Node node,
  required NodeAlertRule rule,
  required String nodeDisplayName,
  required Map<String, int> lastAlertTimestampsMs,
  required DateTime now,
  Duration cooldown = defaultAlertCooldown,
}) {
  final nowMs = now.toUtc().millisecondsSinceEpoch;
  final cooldownMs = cooldown.inMilliseconds;
  final triggered = <TriggeredAlert>[];

  bool isCoolingDown(String key) {
    final lastSent = lastAlertTimestampsMs[key];
    return lastSent != null && (nowMs - lastSent) < cooldownMs;
  }

  final batteryThreshold = rule.lowBatteryPercent;
  if (batteryThreshold != null && node.batteryPercent < batteryThreshold) {
    final key = '${node.nodeId}::battery';
    if (!isCoolingDown(key)) {
      triggered.add(
        TriggeredAlert(
          key: key,
          kind: AlertKind.lowBattery,
          nodeId: node.nodeId,
          nodeDisplayName: nodeDisplayName,
          actualValue: node.batteryPercent,
          thresholdValue: batteryThreshold,
        ),
      );
    }
  }

  final inactivityMinutes = rule.inactivityMinutes;
  if (inactivityMinutes != null &&
      inactivityMinutes > 0 &&
      node.ageS > inactivityMinutes * 60) {
    final key = '${node.nodeId}::inactivity';
    if (!isCoolingDown(key)) {
      triggered.add(
        TriggeredAlert(
          key: key,
          kind: AlertKind.inactivity,
          nodeId: node.nodeId,
          nodeDisplayName: nodeDisplayName,
          actualValue: node.ageS / 60.0,
          thresholdValue: inactivityMinutes.toDouble(),
        ),
      );
    }
  }

  node.sensors.forEach((sensorId, readings) {
    for (final reading in readings) {
      final threshold =
          rule.sensors[NodeAlertRule.sensorKey(sensorId, reading.type)];
      if (threshold == null) {
        continue;
      }

      if (threshold.min != null && reading.value < threshold.min!) {
        final key = '${node.nodeId}::$sensorId::${reading.type}::min';
        if (!isCoolingDown(key)) {
          triggered.add(
            TriggeredAlert(
              key: key,
              kind: AlertKind.sensorBelowMin,
              nodeId: node.nodeId,
              nodeDisplayName: nodeDisplayName,
              sensorId: sensorId,
              sensorName: reading.displayName,
              unit: reading.displayUnit,
              actualValue: reading.value,
              thresholdValue: threshold.min!,
            ),
          );
        }
      }

      if (threshold.max != null && reading.value > threshold.max!) {
        final key = '${node.nodeId}::$sensorId::${reading.type}::max';
        if (!isCoolingDown(key)) {
          triggered.add(
            TriggeredAlert(
              key: key,
              kind: AlertKind.sensorAboveMax,
              nodeId: node.nodeId,
              nodeDisplayName: nodeDisplayName,
              sensorId: sensorId,
              sensorName: reading.displayName,
              unit: reading.displayUnit,
              actualValue: reading.value,
              thresholdValue: threshold.max!,
            ),
          );
        }
      }
    }
  });

  return triggered;
}
