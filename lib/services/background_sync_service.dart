import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../models/node.dart';
import 'api_client.dart';
import 'history_service.dart';
import 'notification_service.dart';
import 'storage_service.dart';

const String backgroundSyncUniqueName = 'sensor_reader_background_sync';
const String backgroundSyncTaskName = 'syncGatewayReadings';
const Duration backgroundSyncFrequency = Duration(minutes: 15);

class BackgroundSyncResult {
  final int gatewayCount;
  final int savedCount;
  final int failedCount;
  final String? firstError;
  final List<Node> syncedNodes;

  const BackgroundSyncResult({
    required this.gatewayCount,
    required this.savedCount,
    required this.failedCount,
    this.firstError,
    this.syncedNodes = const <Node>[],
  });

  bool get allFailed => gatewayCount > 0 && failedCount == gatewayCount;
}

@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    return runBackgroundSync();
  });
}

Future<BackgroundSyncResult> syncAllGateways({
  required StorageService storageService,
  required ApiClient apiClient,
  required HistoryService historyService,
  DateTime? recordedAt,
}) async {
  final gateways = storageService.loadGateways();
  if (gateways.isEmpty) {
    return const BackgroundSyncResult(
      gatewayCount: 0,
      savedCount: 0,
      failedCount: 0,
    );
  }

  final results = await Future.wait(gateways.map(apiClient.fetchNodes));
  var totalInserted = 0;
  var failedCount = 0;
  String? firstError;
  final syncedNodes = <Node>[];

  for (final result in results) {
    if (result.isSuccess) {
      if (result.nodes.isNotEmpty) {
        syncedNodes.addAll(result.nodes.values);
        totalInserted += await historyService.saveGatewayNodes(
          result.gateway.id,
          result.nodes.values,
          recordedAt: recordedAt,
        );
      }
    } else {
      failedCount++;
      firstError ??= result.errorMessage;
    }
  }

  return BackgroundSyncResult(
    gatewayCount: gateways.length,
    savedCount: totalInserted,
    failedCount: failedCount,
    firstError: firstError,
    syncedNodes: syncedNodes,
  );
}

Future<bool> runBackgroundSync({DateTime? now}) async {
  final apiClient = ApiClient();
  final timestampMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
  StorageService? storageService;

  try {
    storageService = await StorageService.create();
    await storageService.reload();
    if (!storageService.isBackgroundSyncEnabled()) {
      return true;
    }

    final historyService = await HistoryService.open();
    final retentionDays = storageService.loadRetentionDays();
    if (retentionDays > 0) {
      try {
        await historyService.pruneOlderThanDays(retentionDays, now: now);
      } on Exception {
        // Retention pruning is best-effort and must not fail history sync.
      }
    }

    final result = await syncAllGateways(
      storageService: storageService,
      apiClient: apiClient,
      historyService: historyService,
      recordedAt: now,
    );

    if (result.allFailed) {
      await storageService.saveBackgroundSyncStatus(
        BackgroundSyncStatus(
          timestampMs: timestampMs,
          isSuccess: false,
          savedCount: 0,
          errorMessage: result.firstError ?? 'All gateways unreachable.',
        ),
      );
      return false;
    }

    if (result.syncedNodes.isNotEmpty) {
      try {
        await NotificationService.initialize();
        await evaluateAndNotifyNodes(
          storageService: storageService,
          nodes: result.syncedNodes,
          now: now,
        );
      } on Exception {
        // Alert notifications are best-effort and must not fail history sync.
      }
    }

    await storageService.saveBackgroundSyncStatus(
      BackgroundSyncStatus(
        timestampMs: timestampMs,
        isSuccess: true,
        savedCount: result.savedCount,
      ),
    );
    return true;
  } on Exception catch (error) {
    if (storageService != null) {
      try {
        await storageService.saveBackgroundSyncStatus(
          BackgroundSyncStatus(
            timestampMs: timestampMs,
            isSuccess: false,
            savedCount: 0,
            errorMessage: error.toString(),
          ),
        );
      } on Exception {
        // Ignore secondary persistence failure in background isolate.
      }
    }
    return false;
  } finally {
    apiClient.close();
  }
}

class BackgroundSyncService {
  const BackgroundSyncService._();

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  static Future<void> initializeAndSchedule({
    bool replaceExisting = false,
  }) async {
    if (!isSupported) {
      return;
    }
    await Workmanager().initialize(backgroundSyncDispatcher);
    await Workmanager().registerPeriodicTask(
      backgroundSyncUniqueName,
      backgroundSyncTaskName,
      frequency: backgroundSyncFrequency,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: replaceExisting
          ? ExistingPeriodicWorkPolicy.update
          : ExistingPeriodicWorkPolicy.keep,
    );
  }

  static Future<void> cancel() async {
    if (!isSupported) {
      return;
    }
    await Workmanager().cancelByUniqueName(backgroundSyncUniqueName);
  }
}
