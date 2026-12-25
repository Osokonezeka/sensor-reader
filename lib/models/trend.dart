import 'historical_reading.dart';
import 'node.dart';
import 'sensor_reading.dart';

const Duration defaultSparklineWindow = Duration(hours: 3);
const Duration defaultTrendWindow = Duration(minutes: 30);
const double defaultTrendDeadband = 0.2;

enum TrendDirection {
  rising,
  falling,
  stable,
}

class PrimarySensorRef {
  final String sensorId;
  final SensorReading reading;

  const PrimarySensorRef({
    required this.sensorId,
    required this.reading,
  });
}

class SensorTrendData {
  final TrendDirection? direction;
  final List<HistoricalReading> readings;

  const SensorTrendData({
    this.direction,
    this.readings = const <HistoricalReading>[],
  });

  bool get hasSparkline => readings.length >= 2;
}

PrimarySensorRef? findPrimarySensor(Node node) {
  const priorityUnits = <String>['°C', '%RH', 'hPa'];
  for (final targetUnit in priorityUnits) {
    for (final entry in node.sensors.entries) {
      for (final reading in entry.value) {
        if (reading.displayUnit == targetUnit) {
          return PrimarySensorRef(sensorId: entry.key, reading: reading);
        }
      }
    }
  }
  return null;
}

TrendDirection? computeTrendDirection(
  List<HistoricalReading> readings, {
  Duration window = defaultTrendWindow,
  double deadband = defaultTrendDeadband,
}) {
  if (readings.length < 2) {
    return null;
  }

  final sorted = readings.toList()
    ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
  final latest = sorted.last;
  final cutoffMs = latest.timestampMs - window.inMilliseconds;

  HistoricalReading? baseline;
  for (final reading in sorted) {
    if (reading.timestampMs >= cutoffMs &&
        !identical(reading, latest) &&
        reading.timestampMs < latest.timestampMs) {
      baseline = reading;
      break;
    }
  }
  if (baseline == null) {
    return null;
  }

  final delta = latest.value - baseline.value;
  if (delta > deadband) {
    return TrendDirection.rising;
  }
  if (delta < -deadband) {
    return TrendDirection.falling;
  }
  return TrendDirection.stable;
}
