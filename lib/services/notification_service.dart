import 'dart:io';
import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../l10n/app_localizations.dart';
import '../models/alert_rule.dart';
import '../models/node.dart';
import 'storage_service.dart';

class NotificationService {
  static const String alertChannelId = 'sensor_alerts';
  static const String alertChannelName = 'Sensor Alerts';
  static const String alertChannelDescription =
      'Threshold alerts for sensor readings and low battery.';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  const NotificationService._();

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  static Future<void> initialize({bool requestPermissions = false}) async {
    if (!isSupported) {
      return;
    }
    if (!_initialized) {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      final darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: requestPermissions,
        requestBadgePermission: requestPermissions,
        requestSoundPermission: requestPermissions,
      );
      await _plugin.initialize(
        settings: InitializationSettings(
          android: androidSettings,
          iOS: darwinSettings,
        ),
      );
      _initialized = true;
    }
    if (requestPermissions && Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    }
  }

  static Future<void> showAlert({
    required TriggeredAlert alert,
    required String title,
    required String body,
  }) async {
    if (!isSupported) {
      return;
    }
    if (!_initialized) {
      await initialize();
    }
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        alertChannelId,
        alertChannelName,
        channelDescription: alertChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    final id = alert.key.hashCode & 0x7fffffff;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }
}

Future<int> evaluateAndNotifyNodes({
  required StorageService storageService,
  required Iterable<Node> nodes,
  DateTime? now,
  Duration cooldown = defaultAlertCooldown,
  Future<void> Function(TriggeredAlert alert, String title, String body)?
      onNotify,
}) async {
  final rules = storageService.loadAlertRules();
  if (rules.isEmpty) {
    return 0;
  }

  final aliases = storageService.loadNodeAliases();
  final cooldowns = Map<String, int>.from(storageService.loadAlertCooldowns());
  final currentTime = now ?? DateTime.now();
  final currentMs = currentTime.toUtc().millisecondsSinceEpoch;
  final locale =
      storageService.loadLocale() ?? PlatformDispatcher.instance.locale;
  final l10n = lookupAppLocalizations(locale);
  final notify = onNotify ??
      (alert, title, body) => NotificationService.showAlert(
            alert: alert,
            title: title,
            body: body,
          );

  var sentCount = 0;
  for (final node in nodes) {
    final rule = rules[node.nodeId];
    if (rule == null || rule.isEmpty) {
      continue;
    }
    final alias = aliases[node.nodeId]?.trim() ?? '';
    final displayName = alias.isNotEmpty ? alias : node.nodeId;
    final alerts = evaluateNodeAlerts(
      node: node,
      rule: rule,
      nodeDisplayName: displayName,
      lastAlertTimestampsMs: cooldowns,
      now: currentTime,
      cooldown: cooldown,
    );

    for (final alert in alerts) {
      final (title, body) = _formatAlertMessage(l10n, alert);
      await notify(alert, title, body);
      cooldowns[alert.key] = currentMs;
      sentCount++;
    }
  }

  if (sentCount > 0) {
    await storageService.saveAlertCooldowns(cooldowns);
  }
  return sentCount;
}

(String, String) _formatAlertMessage(
  AppLocalizations l10n,
  TriggeredAlert alert,
) {
  final actual = _fmt(alert.actualValue);
  final threshold = _fmt(alert.thresholdValue);
  final unit = alert.unit ?? '';
  final unitSuffix = unit.isEmpty ? '' : ' $unit';
  final sensor = alert.sensorName ?? alert.sensorId ?? '';

  switch (alert.kind) {
    case AlertKind.lowBattery:
      return (
        l10n.alertLowBatteryTitle(alert.nodeDisplayName),
        l10n.alertLowBatteryBody(actual, threshold),
      );
    case AlertKind.inactivity:
      return (
        l10n.alertInactivityTitle(alert.nodeDisplayName),
        l10n.alertInactivityBody(
          alert.actualValue.round().toString(),
          threshold,
        ),
      );
    case AlertKind.sensorBelowMin:
      return (
        l10n.alertSensorLowTitle(alert.nodeDisplayName, sensor),
        l10n.alertSensorLowBody('$actual$unitSuffix', '$threshold$unitSuffix'),
      );
    case AlertKind.sensorAboveMax:
      return (
        l10n.alertSensorHighTitle(alert.nodeDisplayName, sensor),
        l10n.alertSensorHighBody('$actual$unitSuffix', '$threshold$unitSuffix'),
      );
  }
}

String _fmt(double value) {
  final formatted = value.toStringAsFixed(1);
  return formatted.replaceFirst(RegExp(r'\.0$'), '');
}
