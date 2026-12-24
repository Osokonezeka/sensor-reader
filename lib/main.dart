import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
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

class SensorReaderApp extends StatelessWidget {
  final StorageService storageService;
  final HistoryService? historyService;

  const SensorReaderApp({
    super.key,
    required this.storageService,
    this.historyService,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sensor Reader',
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: HomeScreen(
        storageService: storageService,
        historyService: historyService,
      ),
    );
  }
}
