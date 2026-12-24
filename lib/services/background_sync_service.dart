import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import 'api_client.dart';
import 'history_service.dart';
import 'storage_service.dart';

const String backgroundSyncUniqueName = 'sensor_reader_background_sync';
const String backgroundSyncTaskName = 'syncGatewayReadings';
const Duration backgroundSyncFrequency = Duration(minutes: 15);

@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    return runBackgroundSync();
  });
}

Future<int> syncAllGateways({
  required StorageService storageService,
  required ApiClient apiClient,
  required HistoryService historyService,
  DateTime? recordedAt,
}) async {
  final gateways = storageService.loadGateways();
  if (gateways.isEmpty) {
    return 0;
  }

  final results = await Future.wait(gateways.map(apiClient.fetchNodes));
  var totalInserted = 0;
  for (final result in results) {
    if (result.isSuccess && result.nodes.isNotEmpty) {
      totalInserted += await historyService.saveGatewayNodes(
        result.gateway.id,
        result.nodes.values,
        recordedAt: recordedAt,
      );
    }
  }
  return totalInserted;
}

Future<bool> runBackgroundSync() async {
  HistoryService? historyService;
  final apiClient = ApiClient();
  try {
    final storageService = await StorageService.create();
    if (!storageService.isBackgroundSyncEnabled()) {
      return true;
    }
    historyService = await HistoryService.open();
    await syncAllGateways(
      storageService: storageService,
      apiClient: apiClient,
      historyService: historyService,
    );
    return true;
  } on Exception {
    return false;
  } finally {
    apiClient.close();
    await historyService?.close();
  }
}

class BackgroundSyncService {
  const BackgroundSyncService._();

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  static Future<void> initializeAndSchedule() async {
    if (!isSupported) {
      return;
    }
    await Workmanager().initialize(backgroundSyncDispatcher);
    await Workmanager().registerPeriodicTask(
      backgroundSyncUniqueName,
      backgroundSyncTaskName,
      frequency: backgroundSyncFrequency,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  static Future<void> cancel() async {
    if (!isSupported) {
      return;
    }
    await Workmanager().cancelByUniqueName(backgroundSyncUniqueName);
  }
}
