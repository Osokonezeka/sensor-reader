class HistoricalReading {
  final int? id;
  final String gatewayId;
  final String nodeId;
  final String sensorId;
  final int type;
  final double value;
  final String unit;
  final int timestampMs;

  const HistoricalReading({
    this.id,
    required this.gatewayId,
    required this.nodeId,
    required this.sensorId,
    required this.type,
    required this.value,
    required this.unit,
    required this.timestampMs,
  });

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'gateway_id': gatewayId,
      'node_id': nodeId,
      'sensor_id': sensorId,
      'type': type,
      'value': value,
      'unit': unit,
      'timestamp_ms': timestampMs,
    };
  }

  factory HistoricalReading.fromMap(Map<String, Object?> map) {
    return HistoricalReading(
      id: map['id'] as int?,
      gatewayId: map['gateway_id']! as String,
      nodeId: map['node_id']! as String,
      sensorId: map['sensor_id']! as String,
      type: map['type']! as int,
      value: (map['value']! as num).toDouble(),
      unit: map['unit']! as String,
      timestampMs: map['timestamp_ms']! as int,
    );
  }
}
