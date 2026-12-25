import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pl.dart';

abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pl'),
  ];

  String get appTitle;
  String get navHome;
  String get navGateways;
  String get navSettings;
  String get pauseAutoRefresh;
  String get resumeAutoRefresh;
  String lastUpdated(String time);
  String get noGatewaysConfigured;
  String get manageGateways;
  String get noNodesLoaded;
  String get noNodesReturned;
  String get retry;
  String gatewayOffline(String name);
  String get unableToReachGateway;
  String saveHistoryError(String error);
  String loadHistoryError(String error);
  String get noPrimaryReadings;
  String ageSeconds(int seconds);
  String ageMinutes(int minutes);
  String ageMinutesSeconds(int minutes, int seconds);
  String ageHours(int hours);
  String get staleLabel;
  String staleAge(String age);
  String get pinNodeTooltip;
  String get unpinNodeTooltip;
  String get gatewaysTitle;
  String get noGatewaysAdded;
  String get editGatewayTooltip;
  String get deleteGatewayTooltip;
  String get addGatewayTooltip;
  String get scanNetworkTooltip;
  String get scanNetworkTitle;
  String get scanDetecting;
  String scanProgress(String subnet, int scanned, int total);
  String get scanNoWifi;
  String get scanNoGatewaysFound;
  String get scanCancelled;
  String scanComplete(int count);
  String get rescan;
  String get close;
  String get add;
  String get alreadySaved;
  String get deleteGatewayTitle;
  String deleteGatewayConfirm(String name, String ip);
  String get cancel;
  String get delete;
  String get save;
  String get clear;
  String gatewayAdded(String name);
  String gatewayUpdated(String name);
  String gatewayDeleted(String name);
  String get addGatewayTitle;
  String get editGatewayTitle;
  String get nameLabel;
  String get nameHint;
  String get nameValidationError;
  String get ipLabel;
  String get ipHint;
  String get ipValidationError;
  String get portLabel;
  String get portValidationError;
  String get testConnection;
  String get testingConnection;
  String get editAliasTooltip;
  String get editNodeNameTitle;
  String get customAliasLabel;
  String nodeIdHelper(String nodeId);
  String get nodeAndGatewaySection;
  String get displayNameLabel;
  String get nodeIdLabel;
  String get gatewayLabel;
  String get gatewayAddressLabel;
  String get telemetrySection;
  String get batteryLabel;
  String get signalSnrLabel;
  String get rssiLabel;
  String get lastRefreshLabel;
  String get sequenceLabel;
  String get updatedAtLabel;
  String get signalExcellent;
  String get signalAcceptable;
  String get signalPoor;
  String get sensorsSection;
  String get technicalDetailsSection;
  String sensorIdLabel(String sensorId);
  String sensorReadingLine(
    String name,
    int type,
    String value,
    String unit,
    int raw,
  );
  String get noSensorsReported;
  String get historySection;
  String get historyUnavailable;
  String get exportCsvTooltip;
  String get noHistoryToExport;
  String exportCsvError(String error);
  String get couldNotRefreshNode;
  String dayRangeLabel(int days);
  String get notEnoughData;
  String get statMin;
  String get statAvg;
  String get statMax;
  String get settingsTitle;
  String get appearanceSection;
  String get themeSystem;
  String get themeLight;
  String get themeDark;
  String get languageSection;
  String get languageSystem;
  String get languageEnglish;
  String get languagePolish;
  String get refreshAndSyncSection;
  String get autoRefreshTitle;
  String get autoRefreshSubtitle;
  String get keepScreenAwakeTitle;
  String get keepScreenAwakeSubtitle;
  String get refreshIntervalDescription;
  String secondsLabel(int seconds);
  String get backgroundSyncTitle;
  String get backgroundSyncSubtitle;
  String get backgroundSyncError;
  String get lastBackgroundSyncNever;
  String lastBackgroundSyncOk(String time, int count);
  String lastBackgroundSyncFailed(String time, String error);
  String get batteryOptimizationNote;
  String get openBatterySettings;
  String get openBatterySettingsError;
  String get dataAndStorageSection;
  String historyDatabaseStats(String size, int count);
  String get retentionPolicyLabel;
  String get retentionUnlimited;
  String retentionDaysOption(int days);
  String get clearHistory;
  String get clearHistoryTitle;
  String get clearAllNodes;
  String get clearAllHistoryConfirm;
  String clearNodeHistoryConfirm(String node);
  String historyCleared(int count);
  String get historyStorageUnavailable;
  String get exportBackup;
  String get importBackup;
  String get importBackupTitle;
  String importBackupConfirm(int gateways, int rules);
  String get restore;
  String get backupRestored;
  String backupExportError(String error);
  String backupImportError(String error);
  String get alertsTooltip;
  String get alertsTitle;
  String get lowBatteryThresholdLabel;
  String get lowBatteryValidationError;
  String get inactivityThresholdLabel;
  String get inactivityValidationError;
  String alertInactivityTitle(String node);
  String alertInactivityBody(String actual, String threshold);
  String minThresholdLabel(String unit);
  String maxThresholdLabel(String unit);
  String get invalidNumberError;
  String get minGreaterThanMaxError;
  String get clearAll;
  String get alertsSaved;
  String alertLowBatteryTitle(String node);
  String alertLowBatteryBody(String value, String threshold);
  String alertSensorLowTitle(String node, String sensor);
  String alertSensorLowBody(String value, String threshold);
  String alertSensorHighTitle(String node, String sensor);
  String alertSensorHighBody(String value, String threshold);
  String get apiGatewayReachable;
  String get apiInvalidConfig;
  String get apiEmptyNodeId;
  String apiHttpError(int statusCode);
  String apiTimeout(String duration);
  String apiUnreachable(String address);
  String apiNetworkError(String details);
  String apiInvalidFormat(String details);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pl':
      return AppLocalizationsPl();
  }
  return AppLocalizationsEn();
}
