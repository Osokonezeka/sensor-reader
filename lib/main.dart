import 'package:flutter/material.dart';

import 'screens/app_shell.dart';
import 'services/background_sync_service.dart';
import 'services/history_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = await StorageService.create();
  HistoryService? historyService;
  try {
    historyService = await HistoryService.open();
  } on Exception {
    historyService = null;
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
  late int _refreshIntervalSeconds;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.storageService.loadThemeMode();
    _refreshIntervalSeconds =
        widget.storageService.loadRefreshIntervalSeconds();
  }

  Future<void> _handleThemeModeChanged(ThemeMode mode) async {
    setState(() {
      _themeMode = mode;
    });
    await widget.storageService.saveThemeMode(mode);
  }

  Future<void> _handleRefreshIntervalChanged(int seconds) async {
    setState(() {
      _refreshIntervalSeconds = seconds;
    });
    await widget.storageService.saveRefreshIntervalSeconds(seconds);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sensor Reader',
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
        refreshIntervalSeconds: _refreshIntervalSeconds,
        onThemeModeChanged: _handleThemeModeChanged,
        onRefreshIntervalChanged: _handleRefreshIntervalChanged,
      ),
    );
  }
}
