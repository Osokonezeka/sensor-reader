import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/historical_reading.dart';
import '../models/node.dart';

const List<int> supportedHistoryDays = <int>[1, 3, 7, 30];

abstract class HistoryStore {
  Future<Map<String, Object?>?> getSyncState(String gatewayId, String nodeId);

  Future<void> upsertSyncState({
    required String gatewayId,
    required String nodeId,
    required int updatedAt,
    required int seq,
  });

  Future<void> insertReadings(List<HistoricalReading> readings);

  Future<List<HistoricalReading>> queryReadings({
    required String nodeId,
    required String sensorId,
    required int type,
    required int sinceMs,
  });

  Future<int> countReadings();

  Future<int> getDatabaseSizeBytes();

  Future<List<String>> listNodeIds();

  Future<int> deleteReadingsOlderThan(int cutoffMs);

  Future<int> deleteReadingsForNode(String nodeId);

  Future<int> clearAllReadings();

  Future<void> close();
}

class SqfliteHistoryStore implements HistoryStore {
  static const String databaseName = 'sensor_reader_history.db';
  static const int databaseVersion = 1;
  static const String readingsTable = 'readings';
  static const String syncStateTable = 'node_sync_state';

  static const String createReadingsTableSql = '''
CREATE TABLE $readingsTable (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  gateway_id TEXT NOT NULL,
  node_id TEXT NOT NULL,
  sensor_id TEXT NOT NULL,
  type INTEGER NOT NULL,
  value REAL NOT NULL,
  unit TEXT NOT NULL,
  timestamp_ms INTEGER NOT NULL
)
''';

  static const String createReadingsIndexSql = '''
CREATE INDEX idx_readings_lookup
ON $readingsTable (node_id, sensor_id, type, timestamp_ms)
''';

  static const String createSyncStateTableSql = '''
CREATE TABLE $syncStateTable (
  gateway_id TEXT NOT NULL,
  node_id TEXT NOT NULL,
  updated_at INTEGER NOT NULL,
  seq INTEGER NOT NULL,
  PRIMARY KEY (gateway_id, node_id)
)
''';

  Database _db;

  SqfliteHistoryStore(this._db);

  static Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, databaseName);
    return openDatabase(
      dbPath,
      version: databaseVersion,
      singleInstance: true,
      onCreate: (database, _) async {
        await database.execute(createReadingsTableSql);
        await database.execute(createReadingsIndexSql);
        await database.execute(createSyncStateTableSql);
      },
    );
  }

  static Future<SqfliteHistoryStore> open() async {
    final db = await _openDatabase();
    return SqfliteHistoryStore(db);
  }

  Future<Database> _ensureOpen() async {
    if (!_db.isOpen) {
      _db = await _openDatabase();
    }
    return _db;
  }

  @override
  Future<Map<String, Object?>?> getSyncState(
    String gatewayId,
    String nodeId,
  ) async {
    final db = await _ensureOpen();
    final rows = await db.query(
      syncStateTable,
      columns: <String>['updated_at', 'seq'],
      where: 'gateway_id = ? AND node_id = ?',
      whereArgs: <Object>[gatewayId, nodeId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<void> upsertSyncState({
    required String gatewayId,
    required String nodeId,
    required int updatedAt,
    required int seq,
  }) async {
    final db = await _ensureOpen();
    await db.insert(
      syncStateTable,
      <String, Object>{
        'gateway_id': gatewayId,
        'node_id': nodeId,
        'updated_at': updatedAt,
        'seq': seq,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> insertReadings(List<HistoricalReading> readings) async {
    if (readings.isEmpty) {
      return;
    }
    final db = await _ensureOpen();
    final batch = db.batch();
    for (final reading in readings) {
      batch.insert(readingsTable, reading.toMap());
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<HistoricalReading>> queryReadings({
    required String nodeId,
    required String sensorId,
    required int type,
    required int sinceMs,
  }) async {
    final db = await _ensureOpen();
    final rows = await db.query(
      readingsTable,
      where: 'node_id = ? AND sensor_id = ? AND type = ? AND timestamp_ms >= ?',
      whereArgs: <Object>[nodeId, sensorId, type, sinceMs],
      orderBy: 'timestamp_ms ASC',
    );
    return rows.map(HistoricalReading.fromMap).toList();
  }

  @override
  Future<int> countReadings() async {
    final db = await _ensureOpen();
    final result = await db.rawQuery('SELECT COUNT(*) FROM $readingsTable');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  @override
  Future<int> getDatabaseSizeBytes() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, databaseName);
    var total = 0;
    for (final path in <String>[dbPath, '$dbPath-wal', '$dbPath-shm']) {
      final file = File(path);
      if (await file.exists()) {
        total += await file.length();
      }
    }
    return total;
  }

  @override
  Future<List<String>> listNodeIds() async {
    final db = await _ensureOpen();
    final rows = await db.rawQuery(
      'SELECT DISTINCT node_id FROM $readingsTable ORDER BY node_id ASC',
    );
    return rows.map((row) => row['node_id']).whereType<String>().toList();
  }

  @override
  Future<int> deleteReadingsOlderThan(int cutoffMs) async {
    final db = await _ensureOpen();
    return db.delete(
      readingsTable,
      where: 'timestamp_ms < ?',
      whereArgs: <Object>[cutoffMs],
    );
  }

  @override
  Future<int> deleteReadingsForNode(String nodeId) async {
    final db = await _ensureOpen();
    await db.delete(
      syncStateTable,
      where: 'node_id = ?',
      whereArgs: <Object>[nodeId],
    );
    return db.delete(
      readingsTable,
      where: 'node_id = ?',
      whereArgs: <Object>[nodeId],
    );
  }

  @override
  Future<int> clearAllReadings() async {
    final db = await _ensureOpen();
    await db.delete(syncStateTable);
    return db.delete(readingsTable);
  }

  @override
  Future<void> close() => _db.close();
}

class HistoryService {
  final HistoryStore _store;

  const HistoryService(this._store);

  static Future<HistoryService> open() async {
    final store = await SqfliteHistoryStore.open();
    return HistoryService(store);
  }

  Future<int> saveNodeReadings(
    String gatewayId,
    Node node, {
    DateTime? recordedAt,
  }) async {
    final lastState = await _store.getSyncState(gatewayId, node.nodeId);
    if (lastState != null &&
        lastState['updated_at'] == node.updatedAt &&
        lastState['seq'] == node.seq) {
      return 0;
    }

    final timestampMs =
        (recordedAt ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final entries = <HistoricalReading>[];
    node.sensors.forEach((sensorId, readings) {
      for (final reading in readings) {
        entries.add(
          HistoricalReading(
            gatewayId: gatewayId,
            nodeId: node.nodeId,
            sensorId: sensorId,
            type: reading.type,
            value: reading.value,
            unit: reading.displayUnit,
            timestampMs: timestampMs,
          ),
        );
      }
    });

    await _store.insertReadings(entries);
    await _store.upsertSyncState(
      gatewayId: gatewayId,
      nodeId: node.nodeId,
      updatedAt: node.updatedAt,
      seq: node.seq,
    );
    return entries.length;
  }

  Future<int> saveGatewayNodes(
    String gatewayId,
    Iterable<Node> nodes, {
    DateTime? recordedAt,
  }) async {
    var totalInserted = 0;
    for (final node in nodes) {
      totalInserted += await saveNodeReadings(
        gatewayId,
        node,
        recordedAt: recordedAt,
      );
    }
    return totalInserted;
  }

  Future<List<HistoricalReading>> getReadings({
    required String nodeId,
    required String sensorId,
    required int type,
    required int days,
    DateTime? now,
  }) async {
    if (!supportedHistoryDays.contains(days)) {
      throw ArgumentError.value(
        days,
        'days',
        'Must be one of: ${supportedHistoryDays.join(', ')}.',
      );
    }

    final referenceMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final sinceMs = referenceMs - Duration(days: days).inMilliseconds;
    return _store.queryReadings(
      nodeId: nodeId,
      sensorId: sensorId,
      type: type,
      sinceMs: sinceMs,
    );
  }

  Future<List<HistoricalReading>> getRecentReadings({
    required String nodeId,
    required String sensorId,
    required int type,
    Duration window = const Duration(hours: 3),
    DateTime? now,
  }) async {
    final referenceMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final sinceMs = referenceMs - window.inMilliseconds;
    return _store.queryReadings(
      nodeId: nodeId,
      sensorId: sensorId,
      type: type,
      sinceMs: sinceMs,
    );
  }

  Future<int> countReadings() => _store.countReadings();

  Future<int> getDatabaseSizeBytes() => _store.getDatabaseSizeBytes();

  Future<List<String>> listNodeIds() => _store.listNodeIds();

  Future<int> pruneOlderThanDays(int days, {DateTime? now}) async {
    if (days <= 0) {
      return 0;
    }
    final referenceMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final cutoffMs = referenceMs - Duration(days: days).inMilliseconds;
    return _store.deleteReadingsOlderThan(cutoffMs);
  }

  Future<int> clearNodeHistory(String nodeId) =>
      _store.deleteReadingsForNode(nodeId);

  Future<int> clearAllHistory() => _store.clearAllReadings();

  Future<void> close() => _store.close();
}
