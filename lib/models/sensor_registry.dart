class SensorTypeInfo {
  final String name;
  final String unit;

  const SensorTypeInfo({
    required this.name,
    required this.unit,
  });
}

class SensorRegistry {
  static const Map<int, SensorTypeInfo> _entries = <int, SensorTypeInfo>{
    101: SensorTypeInfo(name: 'ATH20', unit: '°C'),
    102: SensorTypeInfo(name: 'ATH20', unit: '%RH'),
    103: SensorTypeInfo(name: 'BMP280', unit: '°C'),
    104: SensorTypeInfo(name: 'BMP280', unit: 'hPa'),
    106: SensorTypeInfo(name: 'DS18B20', unit: '°C'),
  };

  const SensorRegistry._();

  static SensorTypeInfo? lookup(int type) => _entries[type];

  static SensorTypeInfo resolve(int type, {String fallbackUnit = ''}) {
    final known = _entries[type];
    if (known != null) {
      return known;
    }
    return SensorTypeInfo(name: 'Sensor #$type', unit: fallbackUnit);
  }
}
