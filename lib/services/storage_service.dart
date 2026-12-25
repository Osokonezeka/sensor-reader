import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/gateway_config.dart';

class StorageService {
  static const String gatewaysKey = 'gateways';
  static const String nodeAliasesKey = 'node_aliases';
  static const String backgroundSyncKey = 'background_sync_enabled';
  static const String themeModeKey = 'theme_mode';
  static const String refreshIntervalSecondsKey = 'refresh_interval_seconds';
  static const String localeCodeKey = 'locale_code';
  static const List<int> supportedRefreshIntervalsSeconds = <int>[5, 10, 30];
  static const List<String> supportedLocaleCodes = <String>['en', 'pl'];
  static const int defaultRefreshIntervalSeconds = 5;

  final SharedPreferences _prefs;

  const StorageService(this._prefs);

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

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

  bool isBackgroundSyncEnabled() {
    return _prefs.getBool(backgroundSyncKey) ?? true;
  }

  Future<void> setBackgroundSyncEnabled(bool enabled) async {
    await _prefs.setBool(backgroundSyncKey, enabled);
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
}
