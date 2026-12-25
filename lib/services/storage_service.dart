import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/alert_rule.dart';
import '../models/gateway_config.dart';
import '../models/node.dart';

class CachedGatewayNodes {
  final String gatewayId;
  final int fetchedAtMs;
  final Map<String, Node> nodes;

  const CachedGatewayNodes({
    required this.gatewayId,
    required this.fetchedAtMs,
    required this.nodes,
  });

  DateTime get fetchedAt =>
      DateTime.fromMillisecondsSinceEpoch(fetchedAtMs, isUtc: true).toLocal();

  Map<String, dynamic> toJson() {
    final encodedNodes = <String, dynamic>{};
    nodes.forEach((key, node) {
      encodedNodes[key] = node.toJson();
    });
    return <String, dynamic>{
      'gateway_id': gatewayId,
      'fetched_at_ms': fetchedAtMs,
      'nodes': encodedNodes,
    };
  }

  factory CachedGatewayNodes.fromJson(Map<String, dynamic> json) {
    final gatewayId = json['gateway_id'];
    final fetchedAtMs = json['fetched_at_ms'];
    final rawNodes = json['nodes'];
    if (gatewayId is! String ||
        fetchedAtMs is! int ||
        rawNodes is! Map<String, dynamic>) {
      throw const FormatException('Invalid cached gateway nodes entry.');
    }
    final nodes = <String, Node>{};
    rawNodes.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        nodes[key] = Node.fromJson(value);
      }
    });
    return CachedGatewayNodes(
      gatewayId: gatewayId,
      fetchedAtMs: fetchedAtMs,
      nodes: Map<String, Node>.unmodifiable(nodes),
    );
  }
}

class BackgroundSyncStatus {
  final int timestampMs;
  final bool isSuccess;
  final int savedCount;
  final String? errorMessage;

  const BackgroundSyncStatus({
    required this.timestampMs,
    required this.isSuccess,
    this.savedCount = 0,
    this.errorMessage,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'timestamp_ms': timestampMs,
      'is_success': isSuccess,
      'saved_count': savedCount,
      if (errorMessage != null) 'error_message': errorMessage,
    };
  }

  factory BackgroundSyncStatus.fromJson(Map<String, dynamic> json) {
    final timestampMs = json['timestamp_ms'];
    final isSuccess = json['is_success'];
    final savedCount = json['saved_count'];
    final errorMessage = json['error_message'];
    if (timestampMs is! int || isSuccess is! bool || savedCount is! int) {
      throw const FormatException('Invalid background sync status.');
    }
    if (errorMessage != null && errorMessage is! String) {
      throw const FormatException('Invalid background sync error message.');
    }
    return BackgroundSyncStatus(
      timestampMs: timestampMs,
      isSuccess: isSuccess,
      savedCount: savedCount,
      errorMessage: errorMessage is String ? errorMessage : null,
    );
  }
}

class StorageService {
  static const String gatewaysKey = 'gateways';
  static const String nodeAliasesKey = 'node_aliases';
  static const String nodeOrderKey = 'node_order';
  static const String lockedNodeIdsKey = 'locked_node_ids';
  static const String backgroundSyncKey = 'background_sync_enabled';
  static const String backgroundSyncStatusKey = 'background_sync_status';
  static const String themeModeKey = 'theme_mode';
  static const String autoRefreshEnabledKey = 'auto_refresh_enabled';
  static const String keepScreenAwakeKey = 'keep_screen_awake';
  static const String refreshIntervalSecondsKey = 'refresh_interval_seconds';
  static const String localeCodeKey = 'locale_code';
  static const String retentionDaysKey = 'history_retention_days';
  static const String cachedNodesKey = 'cached_gateway_nodes';
  static const String alertRulesKey = 'alert_rules';
  static const String alertCooldownsKey = 'alert_cooldowns';
  static const List<int> supportedRefreshIntervalsSeconds = <int>[5, 10, 30];
  static const List<int> supportedRetentionDays = <int>[30, 90, 365, 0];
  static const List<String> supportedLocaleCodes = <String>['en', 'pl'];
  static const int defaultRefreshIntervalSeconds = 5;
  static const int defaultRetentionDays = 0;

  final SharedPreferences _prefs;

  const StorageService(this._prefs);

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  Future<void> reload() => _prefs.reload();

  List<GatewayConfig> loadGateways() {
    final raw = _prefs.getString(gatewaysKey);
    if (raw == null || raw.trim().isEmpty) {
      return <GatewayConfig>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return <GatewayConfig>[];
      }

      final gateways = <GatewayConfig>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          gateways.add(GatewayConfig.fromJson(item));
        }
      }
      return gateways;
    } on FormatException {
      return <GatewayConfig>[];
    }
  }

  Future<void> saveGateways(List<GatewayConfig> gateways) async {
    final encoded = jsonEncode(
      gateways.map((gateway) => gateway.toJson()).toList(),
    );
    await _prefs.setString(gatewaysKey, encoded);
  }

  Future<void> upsertGateway(GatewayConfig gateway) async {
    final gateways = loadGateways();
    final index = gateways.indexWhere((item) => item.id == gateway.id);
    if (index >= 0) {
      gateways[index] = gateway;
    } else {
      gateways.add(gateway);
    }
    await saveGateways(gateways);
  }

  Future<void> deleteGateway(String gatewayId) async {
    final gateways = loadGateways()
      ..removeWhere((item) => item.id == gatewayId);
    await saveGateways(gateways);
  }

  Map<String, String> loadNodeAliases() {
    final raw = _prefs.getString(nodeAliasesKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String, String>{};
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, String>{};
      }

      final aliases = <String, String>{};
      decoded.forEach((nodeId, value) {
        if (value is String && value.trim().isNotEmpty) {
          aliases[nodeId] = value;
        }
      });
      return aliases;
    } on FormatException {
      return <String, String>{};
    }
  }

  Future<void> saveNodeAliases(Map<String, String> aliases) async {
    await _prefs.setString(nodeAliasesKey, jsonEncode(aliases));
  }

  Future<void> setNodeAlias(String nodeId, String alias) async {
    final aliases = loadNodeAliases();
    final trimmed = alias.trim();
    if (trimmed.isEmpty) {
      aliases.remove(nodeId);
    } else {
      aliases[nodeId] = trimmed;
    }
    await saveNodeAliases(aliases);
  }

  Future<void> removeNodeAlias(String nodeId) async {
    final aliases = loadNodeAliases()..remove(nodeId);
    await saveNodeAliases(aliases);
  }

  List<String> loadNodeOrder() {
    final raw = _prefs.getString(nodeOrderKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return <String>[];
      }
      return decoded.whereType<String>().toList();
    } on FormatException {
      return <String>[];
    }
  }

  Future<void> saveNodeOrder(List<String> order) async {
    await _prefs.setString(nodeOrderKey, jsonEncode(order));
  }

  Set<String> loadLockedNodeIds() {
    final raw = _prefs.getString(lockedNodeIdsKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return <String>{};
      }
      return decoded.whereType<String>().toSet();
    } on FormatException {
      return <String>{};
    }
  }

  Future<void> saveLockedNodeIds(Set<String> lockedIds) async {
    await _prefs.setString(lockedNodeIdsKey, jsonEncode(lockedIds.toList()));
  }

  bool isBackgroundSyncEnabled() {
    return _prefs.getBool(backgroundSyncKey) ?? true;
  }

  Future<void> setBackgroundSyncEnabled(bool enabled) async {
    await _prefs.setBool(backgroundSyncKey, enabled);
  }

  BackgroundSyncStatus? loadBackgroundSyncStatus() {
    final raw = _prefs.getString(backgroundSyncStatusKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return BackgroundSyncStatus.fromJson(decoded);
    } on FormatException {
      return null;
    }
  }

  Future<void> saveBackgroundSyncStatus(BackgroundSyncStatus status) async {
    await _prefs.setString(
      backgroundSyncStatusKey,
      jsonEncode(status.toJson()),
    );
  }

  ThemeMode loadThemeMode() {
    switch (_prefs.getString(themeModeKey)) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await _prefs.setString(themeModeKey, mode.name);
  }

  bool isAutoRefreshEnabled() {
    return _prefs.getBool(autoRefreshEnabledKey) ?? true;
  }

  Future<void> setAutoRefreshEnabled(bool enabled) async {
    await _prefs.setBool(autoRefreshEnabledKey, enabled);
  }

  bool isKeepScreenAwakeEnabled() {
    return _prefs.getBool(keepScreenAwakeKey) ?? false;
  }

  Future<void> setKeepScreenAwakeEnabled(bool enabled) async {
    await _prefs.setBool(keepScreenAwakeKey, enabled);
  }

  int loadRefreshIntervalSeconds() {
    final saved = _prefs.getInt(refreshIntervalSecondsKey);
    if (saved != null && supportedRefreshIntervalsSeconds.contains(saved)) {
      return saved;
    }
    return defaultRefreshIntervalSeconds;
  }

  Future<void> saveRefreshIntervalSeconds(int seconds) async {
    if (!supportedRefreshIntervalsSeconds.contains(seconds)) {
      throw ArgumentError.value(
        seconds,
        'seconds',
        'Must be one of: ${supportedRefreshIntervalsSeconds.join(', ')}.',
      );
    }
    await _prefs.setInt(refreshIntervalSecondsKey, seconds);
  }

  Locale? loadLocale() {
    final code = _prefs.getString(localeCodeKey);
    if (code != null && supportedLocaleCodes.contains(code)) {
      return Locale(code);
    }
    return null;
  }

  Future<void> saveLocale(Locale? locale) async {
    if (locale == null) {
      await _prefs.remove(localeCodeKey);
      return;
    }
    final code = locale.languageCode;
    if (!supportedLocaleCodes.contains(code)) {
      throw ArgumentError.value(
        code,
        'locale',
        'Must be one of: ${supportedLocaleCodes.join(', ')}.',
      );
    }
    await _prefs.setString(localeCodeKey, code);
  }

  int loadRetentionDays() {
    final saved = _prefs.getInt(retentionDaysKey);
    if (saved != null && supportedRetentionDays.contains(saved)) {
      return saved;
    }
    return defaultRetentionDays;
  }

  Future<void> saveRetentionDays(int days) async {
    if (!supportedRetentionDays.contains(days)) {
      throw ArgumentError.value(
        days,
        'days',
        'Must be one of: ${supportedRetentionDays.join(', ')}.',
      );
    }
    await _prefs.setInt(retentionDaysKey, days);
  }

  Map<String, CachedGatewayNodes> loadCachedGatewayNodes() {
    final raw = _prefs.getString(cachedNodesKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String, CachedGatewayNodes>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, CachedGatewayNodes>{};
      }
      final cache = <String, CachedGatewayNodes>{};
      decoded.forEach((gatewayId, value) {
        if (value is Map<String, dynamic>) {
          cache[gatewayId] = CachedGatewayNodes.fromJson(value);
        }
      });
      return cache;
    } on FormatException {
      return <String, CachedGatewayNodes>{};
    }
  }

  Future<void> saveCachedGatewayNodes(
    Map<String, CachedGatewayNodes> cache,
  ) async {
    final encoded = <String, dynamic>{};
    cache.forEach((gatewayId, entry) {
      encoded[gatewayId] = entry.toJson();
    });
    await _prefs.setString(cachedNodesKey, jsonEncode(encoded));
  }

  Future<void> upsertCachedGatewayNodes({
    required String gatewayId,
    required Map<String, Node> nodes,
    required DateTime fetchedAt,
  }) async {
    final cache = loadCachedGatewayNodes();
    cache[gatewayId] = CachedGatewayNodes(
      gatewayId: gatewayId,
      fetchedAtMs: fetchedAt.toUtc().millisecondsSinceEpoch,
      nodes: nodes,
    );
    await saveCachedGatewayNodes(cache);
  }

  Future<void> pruneCachedGatewayNodes(Set<String> activeGatewayIds) async {
    final cache = loadCachedGatewayNodes();
    final before = cache.length;
    cache.removeWhere((gatewayId, _) => !activeGatewayIds.contains(gatewayId));
    if (cache.length != before) {
      await saveCachedGatewayNodes(cache);
    }
  }

  Map<String, NodeAlertRule> loadAlertRules() {
    final raw = _prefs.getString(alertRulesKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String, NodeAlertRule>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, NodeAlertRule>{};
      }
      final rules = <String, NodeAlertRule>{};
      decoded.forEach((nodeId, value) {
        if (value is Map<String, dynamic>) {
          final rule = NodeAlertRule.fromJson(value);
          if (!rule.isEmpty) {
            rules[nodeId] = rule;
          }
        }
      });
      return rules;
    } on FormatException {
      return <String, NodeAlertRule>{};
    }
  }

  NodeAlertRule? loadAlertRule(String nodeId) => loadAlertRules()[nodeId];

  Future<void> saveAlertRules(Map<String, NodeAlertRule> rules) async {
    final encoded = <String, dynamic>{};
    rules.forEach((key, value) {
      if (!value.isEmpty) {
        encoded[key] = value.toJson();
      }
    });
    await _prefs.setString(alertRulesKey, jsonEncode(encoded));
  }

  Future<void> saveAlertRule(NodeAlertRule rule) async {
    final rules = loadAlertRules();
    if (rule.isEmpty) {
      rules.remove(rule.nodeId);
    } else {
      rules[rule.nodeId] = rule;
    }
    await saveAlertRules(rules);
  }

  Future<void> removeAlertRule(String nodeId) async {
    final rules = loadAlertRules()..remove(nodeId);
    await saveAlertRules(rules);
  }

  Map<String, int> loadAlertCooldowns() {
    final raw = _prefs.getString(alertCooldownsKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String, int>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, int>{};
      }
      final cooldowns = <String, int>{};
      decoded.forEach((key, value) {
        if (value is int) {
          cooldowns[key] = value;
        }
      });
      return cooldowns;
    } on FormatException {
      return <String, int>{};
    }
  }

  Future<void> saveAlertCooldowns(Map<String, int> cooldowns) async {
    await _prefs.setString(alertCooldownsKey, jsonEncode(cooldowns));
  }
}
