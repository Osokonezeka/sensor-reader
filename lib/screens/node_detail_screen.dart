import 'package:flutter/material.dart';

import '../l10n/api_error_localizer.dart';
import '../l10n/app_localizations.dart';
import '../models/alert_rule.dart';
import '../models/gateway_config.dart';
import '../models/historical_reading.dart';
import '../models/node.dart';
import '../models/node_health.dart';
import '../models/sensor_reading.dart';
import '../services/api_client.dart';
import '../services/csv_exporter.dart';
import '../services/history_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../widgets/health_colors.dart';
import '../widgets/node_alerts_dialog.dart';
import '../widgets/sensor_chart.dart';

class NodeDetailScreen extends StatefulWidget {
  final GatewayConfig gateway;
  final Node initialNode;
  final StorageService storageService;
  final ApiClient apiClient;
  final HistoryService? historyService;

  const NodeDetailScreen({
    super.key,
    required this.gateway,
    required this.initialNode,
    required this.storageService,
    required this.apiClient,
    this.historyService,
  });

  @override
  State<NodeDetailScreen> createState() => _NodeDetailScreenState();
}

class _NodeDetailScreenState extends State<NodeDetailScreen> {
  late Node _node;
  String? _alias;
  bool _hasAlerts = false;
  String? _refreshError;
  int _selectedDays = supportedHistoryDays.first;
  Map<String, List<HistoricalReading>> _historyBySensor =
      <String, List<HistoricalReading>>{};
  bool _isLoadingHistory = false;
  bool _isExportingCsv = false;
  int _historyRequestId = 0;

  @override
  void initState() {
    super.initState();
    _node = widget.initialNode;
    _alias = _loadAlias();
    _hasAlerts = _loadHasAlerts();
    _loadHistory();
  }

  @override
  void didUpdateWidget(covariant NodeDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialNode.nodeId != widget.initialNode.nodeId) {
      _node = widget.initialNode;
      _alias = _loadAlias();
      _hasAlerts = _loadHasAlerts();
      _loadHistory();
    } else if (oldWidget.initialNode != widget.initialNode) {
      _node = widget.initialNode;
    } else if (oldWidget.storageService != widget.storageService) {
      _alias = _loadAlias();
      _hasAlerts = _loadHasAlerts();
    }
  }

  String? _loadAlias() {
    final stored = widget.storageService.loadNodeAliases()[_node.nodeId];
    final trimmed = stored?.trim() ?? '';
    return trimmed.isNotEmpty ? trimmed : null;
  }

  bool _loadHasAlerts() {
    final rule = widget.storageService.loadAlertRule(_node.nodeId);
    return rule != null && !rule.isEmpty;
  }

  String _historyKey(String sensorId, int type) => '$sensorId::$type';

  Future<void> _loadHistory() async {
    final historyService = widget.historyService;
    if (historyService == null) {
      return;
    }

    final requestId = ++_historyRequestId;
    setState(() {
      _isLoadingHistory = true;
    });

    final fetched = <String, List<HistoricalReading>>{};
    try {
      for (final entry in _node.sensors.entries) {
        for (final reading in entry.value) {
          final key = _historyKey(entry.key, reading.type);
          if (fetched.containsKey(key)) {
            continue;
          }
          fetched[key] = await historyService.getReadings(
            nodeId: _node.nodeId,
            sensorId: entry.key,
            type: reading.type,
            days: _selectedDays,
          );
        }
      }
    } on Exception catch (error) {
      if (!mounted || requestId != _historyRequestId) {
        return;
      }
      setState(() {
        _isLoadingHistory = false;
      });
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.loadHistoryError(error.toString())),
          ),
        );
      return;
    }

    if (!mounted || requestId != _historyRequestId) {
      return;
    }
    setState(() {
      _historyBySensor = fetched;
      _isLoadingHistory = false;
    });
  }

  String get _displayName {
    final trimmed = _alias?.trim() ?? '';
    return trimmed.isNotEmpty ? trimmed : _node.nodeId;
  }

  Future<void> _refresh() async {
    final result = await widget.apiClient.fetchNode(
      widget.gateway,
      _node.nodeId,
    );
    if (!mounted) {
      return;
    }

    if (!result.isSuccess) {
      final l10n = AppLocalizations.of(context);
      setState(() {
        _refreshError = localizeApiError(
          l10n: l10n,
          errorCode: result.errorCode,
          errorDetail: result.errorDetail,
          statusCode: result.statusCode,
          fallbackMessage: result.errorMessage ?? l10n.couldNotRefreshNode,
        );
      });
      return;
    }

    final updatedNode = result.node!;
    setState(() {
      _node = updatedNode;
      _alias = _loadAlias();
      _refreshError = null;
    });

    final historyService = widget.historyService;
    if (historyService != null) {
      try {
        await historyService.saveNodeReadings(widget.gateway.id, updatedNode);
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
      await _loadHistory();
    }
  }

  Future<void> _editAlias() async {
    final action = await showDialog<String>(
      context: context,
      builder: (_) => _AliasDialog(
        nodeId: _node.nodeId,
        currentAlias: _alias ?? '',
      ),
    );
    if (action == null) {
      return;
    }

    final trimmed = action.trim();
    if (trimmed.isEmpty) {
      await widget.storageService.removeNodeAlias(_node.nodeId);
    } else {
      await widget.storageService.setNodeAlias(_node.nodeId, trimmed);
    }
    if (!mounted) {
      return;
    }

    setState(() {
      _alias = trimmed.isEmpty ? null : trimmed;
    });
  }

  Future<void> _editAlerts() async {
    final initialRule = widget.storageService.loadAlertRule(_node.nodeId);
    final updatedRule = await showDialog<NodeAlertRule>(
      context: context,
      builder: (_) => NodeAlertsDialog(
        node: _node,
        initialRule: initialRule,
      ),
    );
    if (updatedRule == null) {
      return;
    }

    await widget.storageService.saveAlertRule(updatedRule);
    if (!updatedRule.isEmpty) {
      try {
        await NotificationService.initialize(requestPermissions: true);
      } on Exception {
        // Notification permission request is best-effort.
      }
    }
    if (!mounted) {
      return;
    }

    setState(() {
      _hasAlerts = !updatedRule.isEmpty;
    });
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.alertsSaved)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_displayName),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.alertsTooltip,
            icon: Icon(
              _hasAlerts
                  ? Icons.notifications_active
                  : Icons.notifications_outlined,
            ),
            onPressed: _editAlerts,
          ),
          IconButton(
            tooltip: l10n.editAliasTooltip,
            icon: const Icon(Icons.edit),
            onPressed: _editAlias,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            children: <Widget>[
              if (_refreshError != null)
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _refreshError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              _LiveSummaryCard(node: _node),
              const SizedBox(height: 12),
              _buildHistorySection(l10n),
              const SizedBox(height: 12),
              _TechnicalDetailsCard(
                displayName: _displayName,
                gateway: widget.gateway,
                node: _node,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportCsv() async {
    final l10n = AppLocalizations.of(context);
    final allReadings = <HistoricalReading>[
      for (final list in _historyBySensor.values) ...list,
    ];
    if (allReadings.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.noHistoryToExport)),
        );
      return;
    }

    setState(() {
      _isExportingCsv = true;
    });
    try {
      await exportReadingsCsvFile(
        nodeId: _node.nodeId,
        days: _selectedDays,
        readings: allReadings,
      );
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.exportCsvError(error.toString()))),
        );
    } finally {
      if (mounted) {
        setState(() {
          _isExportingCsv = false;
        });
      }
    }
  }

  Widget _buildHistorySection(AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.historySection,
                style: textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: l10n.exportCsvTooltip,
              icon: _isExportingCsv
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined),
              onPressed: _isExportingCsv ? null : _exportCsv,
            ),
          ],
        ),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          segments: supportedHistoryDays
              .map(
                (days) => ButtonSegment<int>(
                  value: days,
                  label: Text(l10n.dayRangeLabel(days)),
                ),
              )
              .toList(),
          selected: <int>{_selectedDays},
          onSelectionChanged: (selection) {
            final nextDays = selection.first;
            if (nextDays == _selectedDays) {
              return;
            }
            setState(() {
              _selectedDays = nextDays;
            });
            _loadHistory();
          },
        ),
        const SizedBox(height: 8),
        if (widget.historyService == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(l10n.historyUnavailable),
            ),
          )
        else if (_isLoadingHistory && _historyBySensor.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_node.sensors.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(l10n.noSensorsReported),
            ),
          )
        else
          for (final entry in _node.sensors.entries)
            for (final reading in entry.value)
              SensorChart(
                key: ValueKey<String>(
                  'chart-${entry.key}-${reading.type}-$_selectedDays',
                ),
                title: '${reading.displayName} (${entry.key})',
                unit: reading.displayUnit,
                readings:
                    _historyBySensor[_historyKey(entry.key, reading.type)] ??
                        const <HistoricalReading>[],
                days: _selectedDays,
              ),
      ],
    );
  }
}

class _LiveSummaryCard extends StatelessWidget {
  final Node node;

  const _LiveSummaryCard({required this.node});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final batteryPct = node.batteryPercent.round();
    final batteryColor = batteryColorFor(
      classifyBatteryLevel(node.batteryPercent),
      isDark: isDark,
    );
    final signalColor = signalColorFor(node.signalQuality, isDark: isDark);
    final signalLabel = _signalLabel(l10n, node.signalQuality);

    final readings = <(String, SensorReading)>[];
    node.sensors.forEach((sensorId, list) {
      for (final reading in list) {
        readings.add((sensorId, reading));
      }
    });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (readings.isEmpty)
              Text(
                l10n.noSensorsReported,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final entry in readings)
                    _LiveReadingTile(
                      sensorId: entry.$1,
                      reading: entry.$2,
                    ),
                ],
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _SummaryChip(
                  icon: batteryIconFor(batteryPct),
                  color: batteryColor,
                  label: '${node.vbatV.toStringAsFixed(2)} V ($batteryPct%)',
                ),
                _SummaryChip(
                  icon: Icons.signal_cellular_alt,
                  color: signalColor,
                  label: '${_formatValue(node.snrDb)} dB ($signalLabel)',
                ),
                _SummaryChip(
                  icon: Icons.schedule,
                  color: theme.colorScheme.onSurfaceVariant,
                  label: l10n.ageSeconds(node.ageS),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _signalLabel(AppLocalizations l10n, SignalQuality quality) {
    switch (quality) {
      case SignalQuality.excellent:
        return l10n.signalExcellent;
      case SignalQuality.acceptable:
        return l10n.signalAcceptable;
      case SignalQuality.poor:
        return l10n.signalPoor;
    }
  }
}

class _LiveReadingTile extends StatelessWidget {
  final String sensorId;
  final SensorReading reading;

  const _LiveReadingTile({
    required this.sensorId,
    required this.reading,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = reading.displayUnit;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                _readingIcon(unit),
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                '${_formatValue(reading.value)}'
                '${unit.isEmpty ? '' : ' $unit'}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${reading.displayName} • $sensorId',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  IconData _readingIcon(String unit) {
    switch (unit) {
      case '°C':
        return Icons.thermostat;
      case '%RH':
        return Icons.water_drop;
      case 'hPa':
        return Icons.speed;
      default:
        return Icons.sensors;
    }
  }
}

class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _SummaryChip({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _TechnicalDetailsCard extends StatelessWidget {
  final String displayName;
  final GatewayConfig gateway;
  final Node node;

  const _TechnicalDetailsCard({
    required this.displayName,
    required this.gateway,
    required this.node,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final rows = <(String, String)>[
      (l10n.displayNameLabel, displayName),
      (l10n.nodeIdLabel, node.nodeId),
      (l10n.gatewayLabel, gateway.name),
      (l10n.gatewayAddressLabel, '${gateway.ip}:${gateway.port}'),
      (l10n.rssiLabel, '${_formatValue(node.rssiDbm)} dBm'),
      (l10n.sequenceLabel, '${node.seq}'),
      (l10n.updatedAtLabel, formatUptime(node.updatedAt)),
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: false,
        title: Text(
          l10n.technicalDetailsSection,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: <Widget>[
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      row.$1,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    row.$2,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          if (node.sensors.isNotEmpty) ...<Widget>[
            const Divider(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.sensorsSection,
                style: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 6),
            for (final entry in node.sensors.entries) ...<Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.sensorIdLabel(entry.key),
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              for (final reading in entry.value)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      l10n.sensorReadingLine(
                        reading.displayName,
                        reading.type,
                        _formatValue(reading.value),
                        reading.displayUnit,
                        reading.raw,
                      ),
                      style: textTheme.bodySmall,
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AliasDialog extends StatefulWidget {
  final String nodeId;
  final String currentAlias;

  const _AliasDialog({
    required this.nodeId,
    required this.currentAlias,
  });

  @override
  State<_AliasDialog> createState() => _AliasDialogState();
}

class _AliasDialogState extends State<_AliasDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentAlias);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(l10n.editNodeNameTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l10n.customAliasLabel,
          hintText: widget.nodeId,
          helperText: l10n.nodeIdHelper(widget.nodeId),
        ),
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: <Widget>[
        if (widget.currentAlias.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: Text(l10n.clear),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

String _formatValue(double value) {
  final formatted = value.toStringAsFixed(2);
  return formatted.replaceFirst(RegExp(r'\.?0+$'), '');
}
