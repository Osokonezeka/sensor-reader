import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/historical_reading.dart';
import '../models/sensor_registry.dart';

const String csvHeader =
    'timestamp_iso,node_id,sensor_id,sensor_name,value,unit';

String escapeCsvField(String value) {
  final needsQuoting = value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuoting) {
    return value;
  }
  final escaped = value.replaceAll('"', '""');
  return '"$escaped"';
}

String buildReadingsCsv(Iterable<HistoricalReading> readings) {
  final sorted = readings.toList()
    ..sort((a, b) {
      final byTime = a.timestampMs.compareTo(b.timestampMs);
      if (byTime != 0) {
        return byTime;
      }
      final bySensor = a.sensorId.compareTo(b.sensorId);
      if (bySensor != 0) {
        return bySensor;
      }
      return a.type.compareTo(b.type);
    });

  final lines = <String>[csvHeader];
  for (final reading in sorted) {
    final timestampIso = DateTime.fromMillisecondsSinceEpoch(
      reading.timestampMs,
      isUtc: true,
    ).toIso8601String();
    final info = SensorRegistry.resolve(
      reading.type,
      fallbackUnit: reading.unit,
    );
    final unit = reading.unit.isNotEmpty ? reading.unit : info.unit;
    final fields = <String>[
      timestampIso,
      reading.nodeId,
      reading.sensorId,
      info.name,
      reading.value.toString(),
      unit,
    ];
    lines.add(fields.map(escapeCsvField).join(','));
  }

  return lines.join('\n');
}

String sanitizeCsvFileNameSegment(String value) {
  final sanitized = value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  return sanitized.isEmpty ? 'node' : sanitized;
}

Future<void> exportReadingsCsvFile({
  required String nodeId,
  required int days,
  required Iterable<HistoricalReading> readings,
}) async {
  final csv = buildReadingsCsv(readings);
  final tempDir = await getTemporaryDirectory();
  final safeNodeId = sanitizeCsvFileNameSegment(nodeId);
  final filePath = p.join(tempDir.path, '${safeNodeId}_${days}d.csv');
  final file = File(filePath);
  await file.writeAsString(csv, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[
        XFile(file.path, mimeType: 'text/csv'),
      ],
    ),
  );
}
