import 'package:flutter/material.dart';

import '../models/gateway_config.dart';
import '../models/node.dart';
import '../services/api_client.dart';
import '../services/history_service.dart';
import '../services/storage_service.dart';
import '../widgets/node_card.dart';
import 'gateways_screen.dart';
import 'node_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  final StorageService storageService;
  final ApiClient? apiClient;
  final HistoryService? historyService;

  const HomeScreen({
    super.key,
    required this.storageService,
    this.apiClient,
    this.historyService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ApiClient _apiClient;
  late final bool _ownsApiClient;

  List<GatewayConfig> _gateways = <GatewayConfig>[];
  Map<String, String> _aliases = <String, String>{};
  List<GatewayNodesResult> _results = <GatewayNodesResult>[];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? ApiClient();
    _refresh();
  }

  @override
  void dispose() {
    if (_ownsApiClient) {
      _apiClient.close();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    final gateways = widget.storageService.loadGateways();
    final aliases = widget.storageService.loadNodeAliases();

    setState(() {
      _gateways = gateways;
      _aliases = aliases;
      _isLoading = gateways.isNotEmpty;
    });

    if (gateways.isEmpty) {
      setState(() {
        _results = <GatewayNodesResult>[];
        _isLoading = false;
      });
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

    setState(() {
      _results = results;
      _isLoading = false;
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
    } on Exception {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save readings to local history.'),
        ),
      );
    }
  }

  Future<void> _openGatewaysScreen() async {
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
    await _refresh();
  }

  Future<void> _openNodeDetail(GatewayConfig gateway, Node node) async {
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
    setState(() {
      _aliases = widget.storageService.loadNodeAliases();
    });
  }

  List<Widget> _buildContentItems() {
    if (_gateways.isEmpty) {
      return <Widget>[
        _EmptyState(
          icon: Icons.router_outlined,
          message: 'No gateways configured yet.',
          actionLabel: 'Manage Gateways',
          onAction: _openGatewaysScreen,
        ),
      ];
    }

    final failedResults = _results.where((result) => !result.isSuccess);
    final nodeEntries = <(GatewayConfig, Node)>[];
    for (final result in _results) {
      for (final node in result.nodes.values) {
        nodeEntries.add((result.gateway, node));
      }
    }

    final items = <Widget>[
      for (final failed in failedResults)
        _GatewayErrorBanner(result: failed, onRetry: _refresh),
    ];

    if (nodeEntries.isEmpty && !_isLoading) {
      items.add(
        _EmptyState(
          icon: Icons.sensors_off,
          message: failedResults.isNotEmpty
              ? 'No nodes could be loaded.'
              : 'No nodes returned by your gateways yet.',
          actionLabel: 'Retry',
          onAction: _refresh,
        ),
      );
      return items;
    }

    for (final entry in nodeEntries) {
      items.add(
        NodeCard(
          node: entry.$2,
          gatewayName: entry.$1.name,
          alias: _aliases[entry.$2.nodeId],
          onTap: () => _openNodeDetail(entry.$1, entry.$2),
        ),
      );
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildContentItems();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sensor Reader'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Gateways',
            icon: const Icon(Icons.router),
            onPressed: _openGatewaysScreen,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: _isLoading && _results.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: items,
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
    final colorScheme = Theme.of(context).colorScheme;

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
                    '${result.gateway.name} • Offline',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                  Text(
                    result.errorMessage ?? 'Unable to reach gateway.',
                    style: TextStyle(color: colorScheme.onErrorContainer),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry'),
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
