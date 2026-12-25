import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/gateway_config.dart';
import '../services/network_scanner.dart';

class NetworkScanDialog extends StatefulWidget {
  final List<GatewayConfig> existingGateways;
  final Future<String?> Function()? detectLocalIp;

  const NetworkScanDialog({
    super.key,
    required this.existingGateways,
    this.detectLocalIp,
  });

  @override
  State<NetworkScanDialog> createState() => _NetworkScanDialogState();
}

class _NetworkScanDialogState extends State<NetworkScanDialog> {
  ScanCancellationToken? _cancelToken;
  bool _isDetecting = true;
  bool _isScanning = false;
  bool _cancelled = false;
  bool _noWifi = false;
  String? _subnetPrefix;
  int _scanned = 0;
  int _total = 253;
  final List<DiscoveredGateway> _discovered = <DiscoveredGateway>[];

  late final Set<String> _existingEndpoints;

  @override
  void initState() {
    super.initState();
    _existingEndpoints = widget.existingGateways
        .map((gateway) => '${gateway.ip}:${gateway.port}')
        .toSet();
    _startScan();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _startScan() async {
    _cancelToken?.cancel();
    final token = ScanCancellationToken();
    _cancelToken = token;

    setState(() {
      _isDetecting = true;
      _isScanning = false;
      _cancelled = false;
      _noWifi = false;
      _subnetPrefix = null;
      _scanned = 0;
      _discovered.clear();
    });

    final detect = widget.detectLocalIp ?? detectLocalIpv4;
    final localIp = await detect();
    if (!mounted || token.isCancelled) {
      return;
    }

    if (localIp == null) {
      setState(() {
        _isDetecting = false;
        _noWifi = true;
      });
      return;
    }

    final prefix = extractSubnetPrefix(localIp);
    final total = buildSubnetIps(localIp).length;
    setState(() {
      _isDetecting = false;
      _isScanning = true;
      _subnetPrefix = prefix;
      _total = total > 0 ? total : 253;
    });

    await scanSubnet(
      localIp: localIp,
      cancelToken: token,
      onProgress: (scanned, totalCount) {
        if (!mounted || token.isCancelled) {
          return;
        }
        setState(() {
          _scanned = scanned;
          _total = totalCount;
        });
      },
      onDiscovered: (gateway) {
        if (!mounted || token.isCancelled) {
          return;
        }
        setState(() {
          _discovered.add(gateway);
        });
      },
    );

    if (!mounted || token.isCancelled) {
      return;
    }
    setState(() {
      _isScanning = false;
    });
  }

  void _cancelScan() {
    _cancelToken?.cancel();
    setState(() {
      _isDetecting = false;
      _isScanning = false;
      _cancelled = true;
    });
  }

  void _selectGateway(DiscoveredGateway gateway) {
    _cancelToken?.cancel();
    Navigator.of(context).pop(gateway);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isActive = _isDetecting || _isScanning;
    final progressValue =
        _isScanning && _total > 0 ? (_scanned / _total).clamp(0.0, 1.0) : null;

    return AlertDialog(
      title: Text(l10n.scanNetworkTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (isActive) ...<Widget>[
                LinearProgressIndicator(value: progressValue),
                const SizedBox(height: 8),
                Text(
                  _isDetecting
                      ? l10n.scanDetecting
                      : l10n.scanProgress(
                          _subnetPrefix ?? '',
                          _scanned,
                          _total,
                        ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ] else if (_noWifi) ...<Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.wifi_off, color: theme.colorScheme.error),
                    const SizedBox(width: 10),
                    Expanded(child: Text(l10n.scanNoWifi)),
                  ],
                ),
              ] else ...<Widget>[
                Text(
                  _cancelled
                      ? l10n.scanCancelled
                      : l10n.scanComplete(_discovered.length),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (!isActive && !_noWifi && _discovered.isEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Text(
                  l10n.scanNoGatewaysFound,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (_discovered.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                for (final gateway in _discovered)
                  _buildDiscoveredTile(context, l10n, gateway),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        if (isActive)
          TextButton(
            onPressed: _cancelScan,
            child: Text(l10n.cancel),
          )
        else ...<Widget>[
          TextButton(
            onPressed: _startScan,
            child: Text(l10n.rescan),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.close),
          ),
        ],
      ],
    );
  }

  Widget _buildDiscoveredTile(
    BuildContext context,
    AppLocalizations l10n,
    DiscoveredGateway gateway,
  ) {
    final endpoint = '${gateway.ip}:${gateway.port}';
    final isSaved = _existingEndpoints.contains(endpoint);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.router),
      title: Text(endpoint),
      trailing: isSaved
          ? Chip(
              label: Text(l10n.alreadySaved),
              visualDensity: VisualDensity.compact,
            )
          : FilledButton.tonal(
              onPressed: () => _selectGateway(gateway),
              child: Text(l10n.add),
            ),
    );
  }
}
