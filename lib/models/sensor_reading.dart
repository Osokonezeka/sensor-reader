import 'sensor_registry.dart';

class SensorReading {
  final String unit;
  final int type;
  final int raw;
  final double value;

  const SensorReading({
    required this.unit,
    required this.type,
    required this.raw,
    required this.value,
  });

  factory SensorReading.fromJson(Map<String, dynamic> json) {
    final rawUnit = json['unit'];
    if (rawUnit != null && rawUnit is! String) {
      throw const FormatException('Sensor reading "unit" must be a string.');
    }

    final rawType = json['type'];
    if (rawType is! int) {
      throw const FormatException('Sensor reading "type" must be an integer.');
    }

    final rawValue = json['raw'];
    if (rawValue is! num) {
      throw const FormatException('Sensor reading "raw" must be a number.');
    }

    final value = json['value'];
    if (value is! num) {
      throw const FormatException('Sensor reading "value" must be a number.');
    }

    return SensorReading(
      unit: rawUnit is String ? rawUnit : '',
      type: rawType,
      raw: rawValue.toInt(),
      value: value.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'unit': unit,
      'type': type,
      'raw': raw,
      'value': value,
    };
  }

  String get displayName =>
      SensorRegistry.resolve(type, fallbackUnit: unit).name;

  String get displayUnit {
    if (unit.trim().isNotEmpty) {
      return unit;
    }
    return SensorRegistry.resolve(type).unit;
  }
}
