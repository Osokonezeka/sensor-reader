import 'package:flutter/material.dart';

import 'l10n/app_localizations.dart';
import 'screens/app_shell.dart';
import 'services/background_sync_service.dart';
import 'services/history_service.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = await StorageService.create();
  HistoryService? historyService;
  try {
    historyService = await HistoryService.open();
    final retentionDays = storageService.loadRetentionDays();
    if (retentionDays > 0) {
      await historyService.pruneOlderThanDays(retentionDays);
    }
  } on Exception {
    historyService ??= null;
  }

  try {
    await NotificationService.initialize(requestPermissions: false);
  } on Exception {
    // Notifications are best-effort and must not block app startup.
  }

  if (storageService.isBackgroundSyncEnabled()) {
    try {
      await BackgroundSyncService.initializeAndSchedule();
    } on Exception {
      // Background sync is best-effort and must not block app startup.
    }
  }

  runApp(
    SensorReaderApp(
      storageService: storageService,
      historyService: historyService,
    ),
  );
}

class SensorReaderApp extends StatefulWidget {
  final StorageService storageService;
  final HistoryService? historyService;

  const SensorReaderApp({
    super.key,
    required this.storageService,
    this.historyService,
  });

  @override
  State<SensorReaderApp> createState() => _SensorReaderAppState();
}

class _SensorReaderAppState extends State<SensorReaderApp> {
  late ThemeMode _themeMode;
  late bool _autoRefreshEnabled;
  late int _refreshIntervalSeconds;
  Locale? _locale;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.storageService.loadThemeMode();
    _autoRefreshEnabled = widget.storageService.isAutoRefreshEnabled();
    _refreshIntervalSeconds =
        widget.storageService.loadRefreshIntervalSeconds();
    _locale = widget.storageService.loadLocale();
  }

  Future<void> _handleThemeModeChanged(ThemeMode mode) async {
    setState(() {
      _themeMode = mode;
    });
    await widget.storageService.saveThemeMode(mode);
  }

  Future<void> _handleAutoRefreshChanged(bool enabled) async {
    setState(() {
      _autoRefreshEnabled = enabled;
    });
    await widget.storageService.setAutoRefreshEnabled(enabled);
  }

  Future<void> _handleRefreshIntervalChanged(int seconds) async {
    setState(() {
      _refreshIntervalSeconds = seconds;
    });
    await widget.storageService.saveRefreshIntervalSeconds(seconds);
  }

  Future<void> _handleLocaleChanged(Locale? locale) async {
    setState(() {
      _locale = locale;
    });
    await widget.storageService.saveLocale(locale);
  }

  void _handleBackupRestored() {
    setState(() {
      _themeMode = widget.storageService.loadThemeMode();
      _autoRefreshEnabled = widget.storageService.isAutoRefreshEnabled();
      _refreshIntervalSeconds =
          widget.storageService.loadRefreshIntervalSeconds();
      _locale = widget.storageService.loadLocale();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sensor Reader',
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      themeMode: _themeMode,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.light,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: AppShell(
        storageService: widget.storageService,
        historyService: widget.historyService,
        themeMode: _themeMode,
        autoRefreshEnabled: _autoRefreshEnabled,
        refreshIntervalSeconds: _refreshIntervalSeconds,
        locale: _locale,
        onThemeModeChanged: _handleThemeModeChanged,
        onAutoRefreshChanged: _handleAutoRefreshChanged,
        onRefreshIntervalChanged: _handleRefreshIntervalChanged,
        onLocaleChanged: _handleLocaleChanged,
        onBackupRestored: _handleBackupRestored,
      ),
    );
  }
}
