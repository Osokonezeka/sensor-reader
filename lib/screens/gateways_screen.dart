import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/gateway_config.dart';
import '../services/api_client.dart';
import '../services/network_scanner.dart';
import '../services/storage_service.dart';
import '../widgets/gateway_form_dialog.dart';
import '../widgets/network_scan_dialog.dart';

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

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? ApiClient();
    _loadGateways();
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

  Future<void> _openGatewayForm({
    GatewayConfig? existing,
    String? initialIp,
    int? initialPort,
  }) async {
    final result = await showDialog<GatewayConfig>(
      context: context,
      builder: (_) => GatewayFormDialog(
        initialGateway: existing,
        initialIp: initialIp,
        initialPort: initialPort,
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
    final l10n = AppLocalizations.of(context);
    final message = existing == null
        ? l10n.gatewayAdded(result.name)
        : l10n.gatewayUpdated(result.name);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _openNetworkScanner() async {
    final discovered = await showDialog<DiscoveredGateway>(
      context: context,
      builder: (_) => NetworkScanDialog(
        existingGateways: _gateways,
      ),
    );
    if (discovered == null || !mounted) {
      return;
    }
    await _openGatewayForm(
      initialIp: discovered.ip,
      initialPort: discovered.port,
    );
  }

  Future<void> _confirmDelete(GatewayConfig gateway) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteGatewayTitle),
        content: Text(l10n.deleteGatewayConfirm(gateway.name, gateway.ip)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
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
      SnackBar(content: Text(l10n.gatewayDeleted(gateway.name))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.gatewaysTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.scanNetworkTooltip,
            icon: const Icon(Icons.wifi_find),
            onPressed: _openNetworkScanner,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _gateways.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        l10n.noGatewaysAdded,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.tonalIcon(
                        onPressed: _openNetworkScanner,
                        icon: const Icon(Icons.wifi_find),
                        label: Text(l10n.scanNetworkTooltip),
                      ),
                    ],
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
                            tooltip: l10n.editGatewayTooltip,
                            icon: const Icon(Icons.edit),
                            onPressed: () =>
                                _openGatewayForm(existing: gateway),
                          ),
                          IconButton(
                            tooltip: l10n.deleteGatewayTooltip,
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
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addGatewayTooltip,
        onPressed: () => _openGatewayForm(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
