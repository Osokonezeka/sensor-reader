import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/api_error_localizer.dart';
import '../l10n/app_localizations.dart';
import '../models/gateway_config.dart';
import '../models/historical_reading.dart';
import '../models/node.dart';
import '../models/node_order.dart';
import '../models/trend.dart';
import '../services/api_client.dart';
import '../services/history_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../widgets/node_card.dart';
import 'gateways_screen.dart';
import 'node_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  static const Duration defaultRefreshInterval = Duration(seconds: 5);

  final StorageService storageService;
  final ApiClient? apiClient;
  final HistoryService? historyService;
  final Duration refreshInterval;
  final bool autoRefreshEnabled;
  final bool isActiveTab;
  final VoidCallback? onManageGateways;

  const HomeScreen({
    super.key,
    required this.storageService,
    this.apiClient,
    this.historyService,
    this.refreshInterval = defaultRefreshInterval,
    this.autoRefreshEnabled = true,
    this.isActiveTab = true,
    this.onManageGateways,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final ApiClient _apiClient;
  late final bool _ownsApiClient;

  Timer? _pollTimer;
  bool _isAppActive = true;
  bool _isRouteActive = true;
  bool _isRefreshing = false;

  List<GatewayConfig> _gateways = <GatewayConfig>[];
  Map<String, String> _aliases = <String, String>{};
  List<String> _nodeOrder = <String>[];
  Set<String> _lockedNodeIds = <String>{};
  final Map<String, GatewayNodesResult> _successfulResults =
      <String, GatewayNodesResult>{};
  final Map<String, GatewayNodesResult> _failedResults =
      <String, GatewayNodesResult>{};
  final Map<String, DateTime> _lastSuccessByGateway = <String, DateTime>{};
  final Set<String> _cachedOnlyGateways = <String>{};
  Map<String, SensorTrendData> _trendsByNode = <String, SensorTrendData>{};
  int _trendsRequestId = 0;
  DateTime? _lastUpdated;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? ApiClient();
    _loadCachedNodes();
    unawaited(_loadTrends());
    _refresh();
    _syncPolling();
  }

  void _loadCachedNodes() {
    final gateways = widget.storageService.loadGateways();
    final aliases = widget.storageService.loadNodeAliases();
    final cached = widget.storageService.loadCachedGatewayNodes();
    _gateways = gateways;
    _aliases = aliases;
    _nodeOrder = widget.storageService.loadNodeOrder();
    _lockedNodeIds = widget.storageService.loadLockedNodeIds();

    DateTime? latestCachedAt;
    for (final gateway in gateways) {
      final entry = cached[gateway.id];
      if (entry == null || entry.nodes.isEmpty) {
        continue;
      }
      _successfulResults[gateway.id] = GatewayNodesResult(
        gateway: gateway,
        nodes: entry.nodes,
      );
      final fetchedAt = entry.fetchedAt;
      _lastSuccessByGateway[gateway.id] = fetchedAt;
      _cachedOnlyGateways.add(gateway.id);
      if (latestCachedAt == null || fetchedAt.isAfter(latestCachedAt)) {
        latestCachedAt = fetchedAt;
      }
    }
    _lastUpdated = latestCachedAt;
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshInterval != oldWidget.refreshInterval ||
        widget.autoRefreshEnabled != oldWidget.autoRefreshEnabled) {
      _stopPolling();
      _syncPolling();
    }
    if (widget.isActiveTab != oldWidget.isActiveTab) {
      if (widget.isActiveTab) {
        _refresh();
      }
      _syncPolling();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    _syncPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    if (_ownsApiClient) {
      _apiClient.close();
    }
    super.dispose();
  }

  void _syncPolling() {
    final shouldPoll = widget.autoRefreshEnabled &&
        _isAppActive &&
        _isRouteActive &&
        widget.isActiveTab;
    if (shouldPoll) {
      _pollTimer ??= Timer.periodic(
        widget.refreshInterval,
        (_) => _refresh(isBackground: true),
      );
    } else {
      _stopPolling();
    }
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _refresh({bool isBackground = false}) async {
    if (_isRefreshing) {
      return;
    }
    _isRefreshing = true;

    try {
      final gateways = widget.storageService.loadGateways();
      final aliases = widget.storageService.loadNodeAliases();

      setState(() {
        _gateways = gateways;
        _aliases = aliases;
        if (!isBackground && gateways.isNotEmpty) {
          _isLoading = true;
        }
      });

      if (gateways.isEmpty) {
        setState(() {
          _successfulResults.clear();
          _failedResults.clear();
          _lastSuccessByGateway.clear();
          _cachedOnlyGateways.clear();
          _trendsByNode = <String, SensorTrendData>{};
          _isLoading = false;
        });
        await widget.storageService.pruneCachedGatewayNodes(const <String>{});
        return;
      }

      final results = await Future.wait(
        gateways.map(_apiClient.fetchNodes),
      );
      if (!mounted) {
        return;
      }

      await _saveHistory(results);
      if (!mounted) {
        return;
      }

      await _evaluateAlerts(results);
      if (!mounted) {
        return;
      }

      final activeIds = gateways.map((gateway) => gateway.id).toSet();
      final fetchedAt = DateTime.now();
      var anySuccess = false;

      for (final result in results) {
        if (result.isSuccess) {
          await widget.storageService.upsertCachedGatewayNodes(
            gatewayId: result.gateway.id,
            nodes: result.nodes,
            fetchedAt: fetchedAt,
          );
        }
      }
      await widget.storageService.pruneCachedGatewayNodes(activeIds);
      if (!mounted) {
        return;
      }

      setState(() {
        _successfulResults.removeWhere((id, _) => !activeIds.contains(id));
        _failedResults.removeWhere((id, _) => !activeIds.contains(id));
        _lastSuccessByGateway.removeWhere((id, _) => !activeIds.contains(id));
        _cachedOnlyGateways.removeWhere((id) => !activeIds.contains(id));
        for (final result in results) {
          final id = result.gateway.id;
          if (result.isSuccess) {
            _successfulResults[id] = result;
            _failedResults.remove(id);
            _cachedOnlyGateways.remove(id);
            _lastSuccessByGateway[id] = fetchedAt;
            anySuccess = true;
          } else {
            _failedResults[id] = result;
          }
        }
        if (anySuccess) {
          _lastUpdated = fetchedAt;
        }
        _isLoading = false;
      });
      unawaited(_loadTrends());
    } finally {
      _isRefreshing = false;
    }
  }

  String _trendKey(String gatewayId, String nodeId) => '$gatewayId::$nodeId';

  Future<void> _loadTrends() async {
    final historyService = widget.historyService;
    if (historyService == null || _successfulResults.isEmpty) {
      return;
    }

    final requestId = ++_trendsRequestId;
    final entries = <(String, Node)>[];
    for (final result in _successfulResults.values) {
      for (final node in result.nodes.values) {
        entries.add((result.gateway.id, node));
      }
    }

    final nextTrends = <String, SensorTrendData>{};
    try {
      for (final entry in entries) {
        final primary = findPrimarySensor(entry.$2);
        if (primary == null) {
          continue;
        }
        final recent = await historyService.getRecentReadings(
          nodeId: entry.$2.nodeId,
          sensorId: primary.sensorId,
          type: primary.reading.type,
          window: defaultSparklineWindow,
        );
        if (!mounted || requestId != _trendsRequestId) {
          return;
        }
        nextTrends[_trendKey(entry.$1, entry.$2.nodeId)] = SensorTrendData(
          direction: computeTrendDirection(recent),
          readings: recent,
        );
      }
    } on Exception {
      return;
    }

    if (!mounted || requestId != _trendsRequestId) {
      return;
    }
    setState(() {
      _trendsByNode = nextTrends;
    });
  }

  Future<void> _saveHistory(List<GatewayNodesResult> results) async {
    final historyService = widget.historyService;
    if (historyService == null) {
      return;
    }

    try {
      for (final result in results) {
        if (result.isSuccess && result.nodes.isNotEmpty) {
          await historyService.saveGatewayNodes(
            result.gateway.id,
            result.nodes.values,
          );
        }
      }
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.saveHistoryError(error.toString())),
          ),
        );
    }
  }

  Future<void> _evaluateAlerts(List<GatewayNodesResult> results) async {
    final nodes = <Node>[
      for (final result in results)
        if (result.isSuccess) ...result.nodes.values,
    ];
    if (nodes.isEmpty) {
      return;
    }
    try {
      await evaluateAndNotifyNodes(
        storageService: widget.storageService,
        nodes: nodes,
      );
    } on Exception {
      // Alert notifications are best-effort and must not break refresh.
    }
  }

  Future<void> _openGatewaysScreen() async {
    final onManageGateways = widget.onManageGateways;
    if (onManageGateways != null) {
      onManageGateways();
      return;
    }
    _isRouteActive = false;
    _syncPolling();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GatewaysScreen(
          storageService: widget.storageService,
          apiClient: _apiClient,
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    _isRouteActive = true;
    await _refresh();
    _syncPolling();
  }

  Future<void> _openNodeDetail(GatewayConfig gateway, Node node) async {
    _isRouteActive = false;
    _syncPolling();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NodeDetailScreen(
          gateway: gateway,
          initialNode: node,
          storageService: widget.storageService,
          apiClient: _apiClient,
          historyService: widget.historyService,
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    _isRouteActive = true;
    setState(() {
      _aliases = widget.storageService.loadNodeAliases();
    });
    _syncPolling();
  }

  List<(GatewayConfig, Node)> _sortedNodeEntries() {
    final nodeEntries = <(GatewayConfig, Node)>[];
    for (final result in _successfulResults.values) {
      for (final node in result.nodes.values) {
        nodeEntries.add((result.gateway, node));
      }
    }
    return sortBySavedOrder(
      nodeEntries,
      _nodeOrder,
      (entry) => entry.$2.nodeId,
    );
  }

  Future<void> _toggleNodeLock(String nodeId) async {
    final nextLocked = Set<String>.from(_lockedNodeIds);
    if (!nextLocked.add(nodeId)) {
      nextLocked.remove(nodeId);
    }
    setState(() {
      _lockedNodeIds = nextLocked;
    });
    await widget.storageService.saveLockedNodeIds(nextLocked);
  }

  Future<void> _handleReorder(
    List<(GatewayConfig, Node)> sortedEntries,
    int oldIndex,
    int newIndex,
  ) async {
    final currentOrder = sortedEntries.map((entry) => entry.$2.nodeId).toList();
    final updatedVisibleOrder = reorderWithLocks(
      currentOrder: currentOrder,
      oldIndex: oldIndex,
      newIndex: newIndex,
      lockedIds: _lockedNodeIds,
      adjustNewIndex: false,
    );
    final visibleSet = updatedVisibleOrder.toSet();
    final preservedHidden =
        _nodeOrder.where((id) => !visibleSet.contains(id)).toList();
    final nextOrder = <String>[...updatedVisibleOrder, ...preservedHidden];

    setState(() {
      _nodeOrder = nextOrder;
    });
    await widget.storageService.saveNodeOrder(nextOrder);
  }

  Widget _buildHeader(
    AppLocalizations l10n,
    List<(GatewayConfig, Node)> sortedEntries,
  ) {
    if (_gateways.isEmpty) {
      return _EmptyState(
        icon: Icons.router_outlined,
        message: l10n.noGatewaysConfigured,
        actionLabel: l10n.manageGateways,
        onAction: _openGatewaysScreen,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_lastUpdated != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              l10n.lastUpdated(_formatClockTime(_lastUpdated!)),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        for (final failed in _failedResults.values)
          _GatewayErrorBanner(result: failed, onRetry: _refresh),
        if (sortedEntries.isEmpty && !_isLoading)
          _EmptyState(
            icon: Icons.sensors_off,
            message: _failedResults.isNotEmpty
                ? l10n.noNodesLoaded
                : l10n.noNodesReturned,
            actionLabel: l10n.retry,
            onAction: _refresh,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sortedEntries = _gateways.isEmpty
        ? const <(GatewayConfig, Node)>[]
        : _sortedNodeEntries();
    final hasAnyData =
        _successfulResults.isNotEmpty || _failedResults.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: _isLoading && !hasAnyData
              ? const Center(child: CircularProgressIndicator())
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  header: _buildHeader(l10n, sortedEntries),
                  itemCount: sortedEntries.length,
                  onReorderItem: (oldIndex, newIndex) =>
                      _handleReorder(sortedEntries, oldIndex, newIndex),
                  itemBuilder: (context, index) {
                    final entry = sortedEntries[index];
                    final gatewayId = entry.$1.id;
                    final nodeId = entry.$2.nodeId;
                    final isLocked = _lockedNodeIds.contains(nodeId);
                    final trend = _trendsByNode[_trendKey(gatewayId, nodeId)];
                    final itemKey = ValueKey<String>('$gatewayId::$nodeId');
                    final card = NodeCard(
                      key: isLocked ? itemKey : null,
                      node: entry.$2,
                      gatewayName: entry.$1.name,
                      alias: _aliases[nodeId],
                      isStale: _failedResults.containsKey(gatewayId) ||
                          _cachedOnlyGateways.contains(gatewayId),
                      lastSuccessAt: _lastSuccessByGateway[gatewayId],
                      isLocked: isLocked,
                      onToggleLock: () => _toggleNodeLock(nodeId),
                      primaryTrend: trend?.direction,
                      sparklineReadings:
                          trend?.readings ?? const <HistoricalReading>[],
                      onTap: () => _openNodeDetail(entry.$1, entry.$2),
                    );
                    if (isLocked) {
                      return card;
                    }
                    return ReorderableDelayedDragStartListener(
                      key: itemKey,
                      index: index,
                      child: card,
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _GatewayErrorBanner extends StatelessWidget {
  final GatewayNodesResult result;
  final VoidCallback onRetry;

  const _GatewayErrorBanner({
    required this.result,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final errorText = localizeApiError(
      l10n: l10n,
      errorCode: result.errorCode,
      errorDetail: result.errorDetail,
      statusCode: result.statusCode,
      fallbackMessage: result.errorMessage,
    );

    return Card(
      color: colorScheme.errorContainer,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Icon(Icons.cloud_off, color: colorScheme.onErrorContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.gatewayOffline(result.gateway.name),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                  Text(
                    errorText,
                    style: TextStyle(color: colorScheme.onErrorContainer),
                  ),
                ],
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.error,
              ),
              onPressed: onRetry,
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  const _EmptyState({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

String _formatClockTime(DateTime time) {
  final h = time.hour.toString().padLeft(2, '0');
  final m = time.minute.toString().padLeft(2, '0');
  final s = time.second.toString().padLeft(2, '0');
  return '$h:$m:$s';
}
