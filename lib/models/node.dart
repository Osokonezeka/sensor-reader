import 'node_health.dart';
import 'sensor_reading.dart';

class Node {
  final String nodeId;
  final int ageS;
  final int seq;
  final double rssiDbm;
  final int updatedAt;
  final double vbatV;
  final double snrDb;
  final Map<String, List<SensorReading>> sensors;

  const Node({
    required this.nodeId,
    required this.ageS,
    required this.seq,
    required this.rssiDbm,
    required this.updatedAt,
    required this.vbatV,
    required this.snrDb,
    required this.sensors,
  });

  double get batteryPercent => calculateBatteryPercent(vbatV);

  SignalQuality get signalQuality => classifySignalQuality(snrDb);

  factory Node.fromJson(Map<String, dynamic> json) {
    final nodeId = _requireString(json, 'node_id');
    final ageS = _requireIntFromNum(json, 'age_s');
    final seq = json['seq'] == null ? 0 : _requireIntFromNum(json, 'seq');
    final rssiDbm = _requireDouble(json, 'rssi_dbm');
    final updatedAt = _requireIntFromNum(json, 'updated_at');
    final vbatV = _requireDouble(json, 'vbat_v');
    final snrDb = _requireDouble(json, 'snr_db');
    final sensors = _parseSensors(json['sensors']);

    return Node(
      nodeId: nodeId,
      ageS: ageS,
      seq: seq,
      rssiDbm: rssiDbm,
      updatedAt: updatedAt,
      vbatV: vbatV,
      snrDb: snrDb,
      sensors: sensors,
    );
  }

  Map<String, dynamic> toJson() {
    final encodedSensors = <String, dynamic>{};
    sensors.forEach((sensorId, readings) {
      encodedSensors[sensorId] =
          readings.map((reading) => reading.toJson()).toList();
    });
    return <String, dynamic>{
      'node_id': nodeId,
      'age_s': ageS,
      'seq': seq,
      'rssi_dbm': rssiDbm,
      'updated_at': updatedAt,
      'vbat_v': vbatV,
      'snr_db': snrDb,
      'sensors': encodedSensors,
    };
  }

  static Map<String, Node> parseNodesResponse(Map<String, dynamic> json) {
    final rawNodes = json['nodes'];
    if (rawNodes is! Map<String, dynamic>) {
      throw const FormatException('Response "nodes" must be an object.');
    }

    final parsed = <String, Node>{};
    rawNodes.forEach((key, value) {
      if (value is! Map<String, dynamic>) {
        throw FormatException('Node "$key" must be a JSON object.');
      }
      parsed[key] = Node.fromJson(value);
    });
    return Map<String, Node>.unmodifiable(parsed);
  }

  static String _requireString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Node "$key" must be a string.');
    }
    return value;
  }

  static int _requireIntFromNum(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! num) {
      throw FormatException('Node "$key" must be a number.');
    }
    return value.toInt();
  }

  static double _requireDouble(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! num) {
      throw FormatException('Node "$key" must be a number.');
    }
    return value.toDouble();
  }

  static Map<String, List<SensorReading>> _parseSensors(Object? rawSensors) {
    if (rawSensors is! Map<String, dynamic>) {
      throw const FormatException('Node "sensors" must be an object.');
    }

    final parsed = <String, List<SensorReading>>{};
    rawSensors.forEach((sensorId, rawList) {
      if (rawList is! List<dynamic>) {
        throw FormatException('Sensor "$sensorId" must contain a list.');
      }
      final readings = rawList.map((entry) {
        if (entry is! Map<String, dynamic>) {
          throw FormatException(
            'Reading for sensor "$sensorId" must be an object.',
          );
        }
        return SensorReading.fromJson(entry);
      }).toList();
      parsed[sensorId] = List<SensorReading>.unmodifiable(readings);
    });
    return Map<String, List<SensorReading>>.unmodifiable(parsed);
  }
}
