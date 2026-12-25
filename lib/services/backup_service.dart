import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/alert_rule.dart';
import '../models/gateway_config.dart';
import 'storage_service.dart';

const int backupSchemaVersion = 1;

class BackupData {
  final int version;
  final DateTime exportedAt;
  final List<GatewayConfig> gateways;
  final Map<String, String> nodeAliases;
  final Map<String, NodeAlertRule> alertRules;
  final List<String> nodeOrder;
  final Set<String> lockedNodeIds;
  final ThemeMode themeMode;
  final Locale? locale;
  final int refreshIntervalSeconds;
  final bool autoRefreshEnabled;
  final int retentionDays;

  const BackupData({
    this.version = backupSchemaVersion,
    required this.exportedAt,
    required this.gateways,
    required this.nodeAliases,
    required this.alertRules,
    required this.nodeOrder,
    required this.lockedNodeIds,
    required this.themeMode,
    this.locale,
    required this.refreshIntervalSeconds,
    this.autoRefreshEnabled = true,
    this.retentionDays = StorageService.defaultRetentionDays,
  });

  Map<String, dynamic> toJson() {
    final encodedRules = <String, dynamic>{};
    alertRules.forEach((nodeId, rule) {
      if (!rule.isEmpty) {
        encodedRules[nodeId] = rule.toJson();
      }
    });
    return <String, dynamic>{
      'version': version,
      'exported_at': exportedAt.toUtc().toIso8601String(),
      'gateways': gateways.map((gateway) => gateway.toJson()).toList(),
      'node_aliases': nodeAliases,
      'alert_rules': encodedRules,
      'node_order': nodeOrder,
      'locked_node_ids': lockedNodeIds.toList(),
      'preferences': <String, dynamic>{
        'theme_mode': themeMode.name,
        'locale_code': locale?.languageCode,
        'refresh_interval_seconds': refreshIntervalSeconds,
        'auto_refresh_enabled': autoRefreshEnabled,
        'retention_days': retentionDays,
      },
    };
  }
}

BackupData buildBackupData(
  StorageService storageService, {
  DateTime? now,
}) {
  return BackupData(
    version: backupSchemaVersion,
    exportedAt: (now ?? DateTime.now()).toUtc(),
    gateways: storageService.loadGateways(),
    nodeAliases: storageService.loadNodeAliases(),
    alertRules: storageService.loadAlertRules(),
    nodeOrder: storageService.loadNodeOrder(),
    lockedNodeIds: storageService.loadLockedNodeIds(),
    themeMode: storageService.loadThemeMode(),
    locale: storageService.loadLocale(),
    refreshIntervalSeconds: storageService.loadRefreshIntervalSeconds(),
    autoRefreshEnabled: storageService.isAutoRefreshEnabled(),
    retentionDays: storageService.loadRetentionDays(),
  );
}

String encodeBackupJson(BackupData data) {
  return const JsonEncoder.withIndent('  ').convert(data.toJson());
}

BackupData parseBackupJson(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    throw const FormatException('Backup file is not valid JSON.');
  }
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Backup root must be a JSON object.');
  }

  final version = decoded['version'];
  if (version != backupSchemaVersion) {
    throw FormatException('Unsupported backup version: $version.');
  }

  final rawExportedAt = decoded['exported_at'];
  final exportedAt = rawExportedAt is String
      ? (DateTime.tryParse(rawExportedAt) ?? DateTime.now().toUtc())
      : DateTime.now().toUtc();

  final rawGateways = decoded['gateways'];
  if (rawGateways is! List<dynamic>) {
    throw const FormatException('Backup "gateways" must be a list.');
  }
  final gateways = <GatewayConfig>[];
  for (final item in rawGateways) {
    if (item is! Map<String, dynamic>) {
      throw const FormatException('Each gateway entry must be an object.');
    }
    final gateway = GatewayConfig.fromJson(item);
    if (!gateway.isValid) {
      throw FormatException('Invalid gateway configuration: ${gateway.ip}.');
    }
    gateways.add(gateway);
  }

  final rawAliases = decoded['node_aliases'];
  if (rawAliases is! Map<String, dynamic>) {
    throw const FormatException('Backup "node_aliases" must be an object.');
  }
  final nodeAliases = <String, String>{};
  rawAliases.forEach((nodeId, value) {
    if (value is! String) {
      throw FormatException('Alias for "$nodeId" must be a string.');
    }
    if (value.trim().isNotEmpty) {
      nodeAliases[nodeId] = value.trim();
    }
  });

  final rawRules = decoded['alert_rules'];
  if (rawRules is! Map<String, dynamic>) {
    throw const FormatException('Backup "alert_rules" must be an object.');
  }
  final alertRules = <String, NodeAlertRule>{};
  rawRules.forEach((nodeId, value) {
    if (value is! Map<String, dynamic>) {
      throw FormatException('Alert rule for "$nodeId" must be an object.');
    }
    final rule = NodeAlertRule.fromJson(value);
    if (!rule.isEmpty) {
      alertRules[nodeId] = rule;
    }
  });

  final rawOrder = decoded['node_order'];
  if (rawOrder is! List<dynamic> || rawOrder.any((e) => e is! String)) {
    throw const FormatException('Backup "node_order" must be a string list.');
  }
  final nodeOrder = rawOrder.cast<String>().toList();

  final rawLocked = decoded['locked_node_ids'];
  if (rawLocked is! List<dynamic> || rawLocked.any((e) => e is! String)) {
    throw const FormatException(
      'Backup "locked_node_ids" must be a string list.',
    );
  }
  final lockedNodeIds = rawLocked.cast<String>().toSet();

  final rawPrefs = decoded['preferences'];
  if (rawPrefs is! Map<String, dynamic>) {
    throw const FormatException('Backup "preferences" must be an object.');
  }

  final themeMode = _parseThemeMode(rawPrefs['theme_mode']);
  final locale = _parseLocale(rawPrefs['locale_code']);
  final refreshIntervalSeconds = _parseRefreshInterval(
    rawPrefs['refresh_interval_seconds'],
  );
  final rawAutoRefresh = rawPrefs['auto_refresh_enabled'];
  if (rawAutoRefresh != null && rawAutoRefresh is! bool) {
    throw const FormatException('"auto_refresh_enabled" must be a boolean.');
  }
  final rawRetention = rawPrefs['retention_days'];
  final retentionDays = rawRetention == null
      ? StorageService.defaultRetentionDays
      : _parseRetentionDays(rawRetention);

  return BackupData(
    version: backupSchemaVersion,
    exportedAt: exportedAt,
    gateways: gateways,
    nodeAliases: nodeAliases,
    alertRules: alertRules,
    nodeOrder: nodeOrder,
    lockedNodeIds: lockedNodeIds,
    themeMode: themeMode,
    locale: locale,
    refreshIntervalSeconds: refreshIntervalSeconds,
    autoRefreshEnabled: rawAutoRefresh is bool ? rawAutoRefresh : true,
    retentionDays: retentionDays,
  );
}

ThemeMode _parseThemeMode(Object? raw) {
  switch (raw) {
    case 'system':
      return ThemeMode.system;
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      throw FormatException('Invalid theme_mode: $raw.');
  }
}

Locale? _parseLocale(Object? raw) {
  if (raw == null) {
    return null;
  }
  if (raw is String && StorageService.supportedLocaleCodes.contains(raw)) {
    return Locale(raw);
  }
  throw FormatException('Invalid locale_code: $raw.');
}

int _parseRefreshInterval(Object? raw) {
  if (raw is int &&
      StorageService.supportedRefreshIntervalsSeconds.contains(raw)) {
    return raw;
  }
  throw FormatException('Invalid refresh_interval_seconds: $raw.');
}

int _parseRetentionDays(Object? raw) {
  if (raw is int && StorageService.supportedRetentionDays.contains(raw)) {
    return raw;
  }
  throw FormatException('Invalid retention_days: $raw.');
}

Future<void> applyBackupData(
  StorageService storageService,
  BackupData data,
) async {
  await storageService.saveGateways(data.gateways);
  await storageService.saveNodeAliases(data.nodeAliases);
  await storageService.saveAlertRules(data.alertRules);
  await storageService.saveNodeOrder(data.nodeOrder);
  await storageService.saveLockedNodeIds(data.lockedNodeIds);
  await storageService.saveThemeMode(data.themeMode);
  await storageService.saveLocale(data.locale);
  await storageService.saveRefreshIntervalSeconds(data.refreshIntervalSeconds);
  await storageService.setAutoRefreshEnabled(data.autoRefreshEnabled);
  await storageService.saveRetentionDays(data.retentionDays);
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

Future<void> exportBackupFile(StorageService storageService) async {
  final now = DateTime.now();
  final data = buildBackupData(storageService, now: now);
  final jsonText = encodeBackupJson(data);
  final tempDir = await getTemporaryDirectory();
  final stamp = '${now.year}${_twoDigits(now.month)}${_twoDigits(now.day)}';
  final filePath = p.join(tempDir.path, 'sensor_reader_backup_$stamp.json');
  final file = File(filePath);
  await file.writeAsString(jsonText, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[
        XFile(file.path, mimeType: 'application/json'),
      ],
    ),
  );
}

Future<BackupData?> pickAndParseBackupFile() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const <String>['json'],
  );
  if (file == null) {
    return null;
  }
  final bytes = await file.readAsBytes();
  final rawText = utf8.decode(bytes);
  return parseBackupJson(rawText);
}
