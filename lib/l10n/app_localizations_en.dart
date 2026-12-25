import 'app_localizations.dart';

class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Sensor Reader';

  @override
  String get navHome => 'Home';

  @override
  String get navGateways => 'Gateways';

  @override
  String get navSettings => 'Settings';

  @override
  String get pauseAutoRefresh => 'Pause auto-refresh';

  @override
  String get resumeAutoRefresh => 'Resume auto-refresh';

  @override
  String lastUpdated(String time) => 'Last updated: $time';

  @override
  String get noGatewaysConfigured => 'No gateways configured yet.';

  @override
  String get manageGateways => 'Manage Gateways';

  @override
  String get noNodesLoaded => 'No nodes could be loaded.';

  @override
  String get noNodesReturned => 'No nodes returned by your gateways yet.';

  @override
  String get retry => 'Retry';

  @override
  String gatewayOffline(String name) => '$name • Offline';

  @override
  String get unableToReachGateway => 'Unable to reach gateway.';

  @override
  String saveHistoryError(String error) =>
      'Could not save readings to local history: $error';

  @override
  String loadHistoryError(String error) =>
      'Could not load historical readings: $error';

  @override
  String get noPrimaryReadings => 'No primary readings available.';

  @override
  String ageSeconds(int seconds) => '${seconds}s ago';

  @override
  String ageMinutes(int minutes) => '${minutes}m ago';

  @override
  String ageMinutesSeconds(int minutes, int seconds) =>
      '${minutes}m ${seconds}s ago';

  @override
  String ageHours(int hours) => '${hours}h ago';

  @override
  String get staleLabel => 'Stale';

  @override
  String staleAge(String age) => 'Stale • $age';

  @override
  String get pinNodeTooltip => 'Pin card position';

  @override
  String get unpinNodeTooltip => 'Unpin card position';

  @override
  String get gatewaysTitle => 'Gateways';

  @override
  String get noGatewaysAdded =>
      'No gateways added yet. Tap + to add a gateway.';

  @override
  String get editGatewayTooltip => 'Edit gateway';

  @override
  String get deleteGatewayTooltip => 'Delete gateway';

  @override
  String get addGatewayTooltip => 'Add gateway';

  @override
  String get scanNetworkTooltip => 'Scan network';

  @override
  String get scanNetworkTitle => 'Scan local network';

  @override
  String get scanDetecting => 'Detecting local Wi-Fi network...';

  @override
  String scanProgress(String subnet, int scanned, int total) =>
      'Scanning $subnet.x ($scanned/$total)...';

  @override
  String get scanNoWifi =>
      'No local Wi-Fi network detected. Connect to Wi-Fi and try again.';

  @override
  String get scanNoGatewaysFound => 'No gateways found on this network.';

  @override
  String get scanCancelled => 'Scan cancelled.';

  @override
  String scanComplete(int count) => 'Scan complete ($count found).';

  @override
  String get rescan => 'Scan again';

  @override
  String get close => 'Close';

  @override
  String get add => 'Add';

  @override
  String get alreadySaved => 'Saved';

  @override
  String get deleteGatewayTitle => 'Delete Gateway';

  @override
  String deleteGatewayConfirm(String name, String ip) =>
      'Delete "$name" ($ip)?';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get clear => 'Clear';

  @override
  String gatewayAdded(String name) => 'Gateway "$name" added.';

  @override
  String gatewayUpdated(String name) => 'Gateway "$name" updated.';

  @override
  String gatewayDeleted(String name) => 'Gateway "$name" deleted.';

  @override
  String get addGatewayTitle => 'Add Gateway';

  @override
  String get editGatewayTitle => 'Edit Gateway';

  @override
  String get nameLabel => 'Name';

  @override
  String get nameHint => 'e.g. Home Gateway';

  @override
  String get nameValidationError => 'Enter a gateway name.';

  @override
  String get ipLabel => 'IP Address';

  @override
  String get ipHint => 'e.g. 192.168.1.50';

  @override
  String get ipValidationError => 'Enter a valid IPv4 address.';

  @override
  String get portLabel => 'Port';

  @override
  String get portValidationError => 'Enter a port between 1 and 65535.';

  @override
  String get testConnection => 'Test Connection';

  @override
  String get testingConnection => 'Testing...';

  @override
  String get editAliasTooltip => 'Edit alias';

  @override
  String get editNodeNameTitle => 'Edit Node Name';

  @override
  String get customAliasLabel => 'Custom alias';

  @override
  String nodeIdHelper(String nodeId) => 'Node ID ($nodeId) never changes.';

  @override
  String get nodeAndGatewaySection => 'Node & Gateway';

  @override
  String get displayNameLabel => 'Display Name';

  @override
  String get nodeIdLabel => 'Node ID';

  @override
  String get gatewayLabel => 'Gateway';

  @override
  String get gatewayAddressLabel => 'Gateway Address';

  @override
  String get telemetrySection => 'Telemetry';

  @override
  String get batteryLabel => 'Battery';

  @override
  String get signalSnrLabel => 'Signal (SNR)';

  @override
  String get rssiLabel => 'RSSI';

  @override
  String get lastRefreshLabel => 'Last Refresh';

  @override
  String get sequenceLabel => 'Sequence (seq)';

  @override
  String get updatedAtLabel => 'Updated At';

  @override
  String get signalExcellent => 'Excellent';

  @override
  String get signalAcceptable => 'Acceptable';

  @override
  String get signalPoor => 'Poor';

  @override
  String get sensorsSection => 'Sensors';

  @override
  String get technicalDetailsSection => 'Technical details';

  @override
  String sensorIdLabel(String sensorId) => 'Sensor ID: $sensorId';

  @override
  String sensorReadingLine(
    String name,
    int type,
    String value,
    String unit,
    int raw,
  ) =>
      '$name (type $type): $value $unit (raw: $raw)';

  @override
  String get noSensorsReported => 'No sensors reported by this node.';

  @override
  String get historySection => 'History';

  @override
  String get historyUnavailable => 'History storage is not available.';

  @override
  String get exportCsvTooltip => 'Export CSV';

  @override
  String get noHistoryToExport =>
      'No historical data to export for this range.';

  @override
  String exportCsvError(String error) => 'Could not export CSV: $error';

  @override
  String get couldNotRefreshNode => 'Could not refresh node.';

  @override
  String dayRangeLabel(int days) => '${days}D';

  @override
  String get notEnoughData => 'Not enough data yet';

  @override
  String get statMin => 'Min';

  @override
  String get statAvg => 'Avg';

  @override
  String get statMax => 'Max';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get appearanceSection => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageSection => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePolish => 'Polski';

  @override
  String get refreshAndSyncSection => 'Refresh & Sync';

  @override
  String get autoRefreshTitle => 'Auto-refresh while open';

  @override
  String get autoRefreshSubtitle =>
      'Periodically polls gateways while the app is open.';

  @override
  String get keepScreenAwakeTitle => 'Keep screen awake';

  @override
  String get keepScreenAwakeSubtitle =>
      'Prevents the screen from turning off while the app is open.';

  @override
  String get refreshIntervalDescription =>
      'Live refresh interval while the app is open.';

  @override
  String secondsLabel(int seconds) => '${seconds}s';

  @override
  String get backgroundSyncTitle => 'Background sync (~15 min)';

  @override
  String get backgroundSyncSubtitle =>
      'Saves readings when closed while on your local network.';

  @override
  String get backgroundSyncError =>
      'Could not update background sync schedule.';

  @override
  String get lastBackgroundSyncNever => 'Last background sync: Never';

  @override
  String lastBackgroundSyncOk(String time, int count) =>
      'Last background sync: $time (OK • $count saved)';

  @override
  String lastBackgroundSyncFailed(String time, String error) =>
      'Last background sync: $time ($error)';

  @override
  String get batteryOptimizationNote =>
      'Tip: On Android, disable battery optimization for Sensor Reader if '
      'background sync is delayed by the OS.';

  @override
  String get openBatterySettings => 'Open battery settings';

  @override
  String get openBatterySettingsError => 'Could not open battery settings.';

  @override
  String get dataAndStorageSection => 'Data & Storage';

  @override
  String historyDatabaseStats(String size, int count) =>
      'Database: $size • $count readings';

  @override
  String get retentionPolicyLabel => 'History retention';

  @override
  String get retentionUnlimited => 'Unlimited';

  @override
  String retentionDaysOption(int days) => '$days days';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get clearHistoryTitle => 'Clear history';

  @override
  String get clearAllNodes => 'All nodes';

  @override
  String get clearAllHistoryConfirm =>
      'Delete all stored readings for every node? This cannot be undone.';

  @override
  String clearNodeHistoryConfirm(String node) =>
      'Delete all stored readings for $node? This cannot be undone.';

  @override
  String historyCleared(int count) => 'Cleared $count readings.';

  @override
  String get historyStorageUnavailable => 'History database is unavailable.';

  @override
  String get exportBackup => 'Export backup';

  @override
  String get importBackup => 'Import backup';

  @override
  String get importBackupTitle => 'Restore backup';

  @override
  String importBackupConfirm(int gateways, int rules) =>
      'Replace current settings with this backup ($gateways gateways, '
      '$rules alert rules)?';

  @override
  String get restore => 'Restore';

  @override
  String get backupRestored => 'Backup restored.';

  @override
  String backupExportError(String error) => 'Could not export backup: $error';

  @override
  String backupImportError(String error) => 'Invalid backup file: $error';

  @override
  String get alertsTooltip => 'Alerts';

  @override
  String get alertsTitle => 'Node Alerts';

  @override
  String get lowBatteryThresholdLabel => 'Low battery alert (%)';

  @override
  String get lowBatteryValidationError => 'Enter a value between 1 and 100.';

  @override
  String get inactivityThresholdLabel => 'Inactivity alert (min)';

  @override
  String get inactivityValidationError =>
      'Enter a whole number greater than 0.';

  @override
  String alertInactivityTitle(String node) => 'No data: $node';

  @override
  String alertInactivityBody(String actual, String threshold) =>
      'No fresh reading for $actual min (limit: $threshold min).';

  @override
  String minThresholdLabel(String unit) => 'Min ($unit)';

  @override
  String maxThresholdLabel(String unit) => 'Max ($unit)';

  @override
  String get invalidNumberError => 'Enter a valid number.';

  @override
  String get minGreaterThanMaxError => 'Min must be less than or equal to Max.';

  @override
  String get clearAll => 'Clear all';

  @override
  String get alertsSaved => 'Alerts saved.';

  @override
  String alertLowBatteryTitle(String node) => 'Low battery: $node';

  @override
  String alertLowBatteryBody(String value, String threshold) =>
      'Battery is at $value% (below $threshold%).';

  @override
  String alertSensorLowTitle(String node, String sensor) =>
      'Low reading: $node ($sensor)';

  @override
  String alertSensorLowBody(String value, String threshold) =>
      'Value $value dropped below $threshold.';

  @override
  String alertSensorHighTitle(String node, String sensor) =>
      'High reading: $node ($sensor)';

  @override
  String alertSensorHighBody(String value, String threshold) =>
      'Value $value exceeded $threshold.';

  @override
  String get apiGatewayReachable => 'Gateway reachable.';

  @override
  String get apiInvalidConfig => 'Invalid gateway IP address or port.';

  @override
  String get apiEmptyNodeId => 'Node ID cannot be empty.';

  @override
  String apiHttpError(int statusCode) => 'Gateway returned HTTP $statusCode.';

  @override
  String apiTimeout(String duration) => 'Connection timed out after $duration.';

  @override
  String apiUnreachable(String address) =>
      'Could not reach gateway at $address.';

  @override
  String apiNetworkError(String details) => 'Network error: $details';

  @override
  String apiInvalidFormat(String details) =>
      'Invalid response format: $details';
}
