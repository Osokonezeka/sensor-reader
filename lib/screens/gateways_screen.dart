import 'package:flutter/material.dart';

import '../models/gateway_config.dart';
import '../services/api_client.dart';
import '../services/background_sync_service.dart';
import '../services/storage_service.dart';
import '../widgets/gateway_form_dialog.dart';

class GatewaysScreen extends StatefulWidget {
  final StorageService storageService;
  final ApiClient? apiClient;

  const GatewaysScreen({
    super.key,
    required this.storageService,
    this.apiClient,
  });

  @override
  State<GatewaysScreen> createState() => _GatewaysScreenState();
}

class _GatewaysScreenState extends State<GatewaysScreen> {
  late final ApiClient _apiClient;
  late final bool _ownsApiClient;
  List<GatewayConfig> _gateways = <GatewayConfig>[];
  bool _backgroundSyncEnabled = true;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? ApiClient();
    _backgroundSyncEnabled = widget.storageService.isBackgroundSyncEnabled();
    _loadGateways();
  }

  Future<void> _toggleBackgroundSync(bool enabled) async {
    setState(() {
      _backgroundSyncEnabled = enabled;
    });
    await widget.storageService.setBackgroundSyncEnabled(enabled);
    try {
      if (enabled) {
        await BackgroundSyncService.initializeAndSchedule();
      } else {
        await BackgroundSyncService.cancel();
      }
    } on Exception {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update background sync schedule.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    if (_ownsApiClient) {
      _apiClient.close();
    }
    super.dispose();
  }

  void _loadGateways() {
    _gateways = widget.storageService.loadGateways();
  }

  Future<void> _openGatewayForm({GatewayConfig? existing}) async {
    final result = await showDialog<GatewayConfig>(
      context: context,
      builder: (_) => GatewayFormDialog(
        initialGateway: existing,
        apiClient: _apiClient,
      ),
    );
    if (result == null) {
      return;
    }

    await widget.storageService.upsertGateway(result);
    if (!mounted) {
      return;
    }

    setState(_loadGateways);
    final action = existing == null ? 'added' : 'updated';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Gateway "${result.name}" $action.')),
    );
  }

  Future<void> _confirmDelete(GatewayConfig gateway) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Gateway'),
        content: Text('Delete "${gateway.name}" (${gateway.ip})?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    await widget.storageService.deleteGateway(gateway.id);
    if (!mounted) {
      return;
    }

    setState(_loadGateways);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Gateway "${gateway.name}" deleted.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gateways'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            SwitchListTile(
              title: const Text('Background sync (~15 min)'),
              subtitle: const Text(
                'Saves readings when closed while on your local network.',
              ),
              value: _backgroundSyncEnabled,
              onChanged: _toggleBackgroundSync,
            ),
            const Divider(height: 1),
            Expanded(
              child: _gateways.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No gateways added yet. Tap + to add a gateway.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                      itemCount: _gateways.length,
                      itemBuilder: (context, index) {
                        final gateway = _gateways[index];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.router),
                            title: Text(gateway.name),
                            subtitle: Text('${gateway.ip}:${gateway.port}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                IconButton(
                                  tooltip: 'Edit gateway',
                                  icon: const Icon(Icons.edit),
                                  onPressed: () =>
                                      _openGatewayForm(existing: gateway),
                                ),
                                IconButton(
                                  tooltip: 'Delete gateway',
                                  icon: const Icon(Icons.delete),
                                  onPressed: () => _confirmDelete(gateway),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add gateway',
        onPressed: () => _openGatewayForm(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
