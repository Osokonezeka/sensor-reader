import 'package:flutter/material.dart';

import '../l10n/api_error_localizer.dart';
import '../l10n/app_localizations.dart';
import '../models/gateway_config.dart';
import '../models/historical_reading.dart';
import '../models/node.dart';
import '../models/node_health.dart';
import '../models/sensor_reading.dart';
import '../services/api_client.dart';
import '../services/history_service.dart';
import '../services/storage_service.dart';
import '../widgets/health_colors.dart';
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
  String? _refreshError;
  int _selectedDays = supportedHistoryDays.first;
  Map<String, List<HistoricalReading>> _historyBySensor =
      <String, List<HistoricalReading>>{};
  bool _isLoadingHistory = false;
  int _historyRequestId = 0;

  @override
  void initState() {
    super.initState();
    _node = widget.initialNode;
    _alias = _loadAlias();
    _loadHistory();
  }

  @override
  void didUpdateWidget(covariant NodeDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialNode.nodeId != widget.initialNode.nodeId) {
      _node = widget.initialNode;
      _alias = _loadAlias();
      _loadHistory();
    } else if (oldWidget.initialNode != widget.initialNode) {
      _node = widget.initialNode;
    } else if (oldWidget.storageService != widget.storageService) {
      _alias = _loadAlias();
    }
  }

  String? _loadAlias() {
    final stored = widget.storageService.loadNodeAliases()[_node.nodeId];
    final trimmed = stored?.trim() ?? '';
    return trimmed.isNotEmpty ? trimmed : null;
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final batteryPct = _node.batteryPercent.round();
    final batteryColor = batteryColorFor(
      classifyBatteryLevel(_node.batteryPercent),
      isDark: isDark,
    );
    final signalColor = signalColorFor(_node.signalQuality, isDark: isDark);
    final signalLabel = _signalLabel(l10n, _node.signalQuality);

    return Scaffold(
      appBar: AppBar(
        title: Text(_displayName),
        actions: <Widget>[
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
              _InfoCard(
                title: l10n.nodeAndGatewaySection,
                rows: <_InfoRow>[
                  _InfoRow(l10n.displayNameLabel, _displayName),
                  _InfoRow(l10n.nodeIdLabel, _node.nodeId),
                  _InfoRow(l10n.gatewayLabel, widget.gateway.name),
                  _InfoRow(
                    l10n.gatewayAddressLabel,
                    '${widget.gateway.ip}:${widget.gateway.port}',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _InfoCard(
                title: l10n.telemetrySection,
                rows: <_InfoRow>[
                  _InfoRow(
                    l10n.batteryLabel,
                    '${_node.vbatV.toStringAsFixed(2)} V ($batteryPct%)',
                    valueIcon: batteryIconFor(batteryPct),
                    valueColor: batteryColor,
                  ),
                  _InfoRow(
                    l10n.signalSnrLabel,
                    '${_formatValue(_node.snrDb)} dB ($signalLabel)',
                    valueColor: signalColor,
                  ),
                  _InfoRow(
                    l10n.rssiLabel,
                    '${_formatValue(_node.rssiDbm)} dBm',
                  ),
                  _InfoRow(l10n.lastRefreshLabel, l10n.ageSeconds(_node.ageS)),
                  _InfoRow(l10n.sequenceLabel, '${_node.seq}'),
                  _InfoRow(l10n.updatedAtLabel, '${_node.updatedAt}'),
                ],
              ),
              const SizedBox(height: 8),
              _SensorsCard(sensors: _node.sensors),
              const SizedBox(height: 8),
              _buildHistorySection(l10n),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistorySection(AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            l10n.historySection,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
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

class _InfoRow {
  final String label;
  final String value;
  final IconData? valueIcon;
  final Color? valueColor;

  const _InfoRow(
    this.label,
    this.value, {
    this.valueIcon,
    this.valueColor,
  });
}

class _InfoCard extends StatelessWidget {
  final String title;
  final List<_InfoRow> rows;

  const _InfoCard({
    required this.title,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        row.label,
                        style: textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (row.valueIcon != null) ...<Widget>[
                      Icon(
                        row.valueIcon,
                        size: 18,
                        color: row.valueColor,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      row.value,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: row.valueColor,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SensorsCard extends StatelessWidget {
  final Map<String, List<SensorReading>> sensors;

  const _SensorsCard({required this.sensors});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.sensorsSection,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (sensors.isEmpty)
              Text(l10n.noSensorsReported)
            else
              for (final entry in sensors.entries) ...<Widget>[
                Text(
                  l10n.sensorIdLabel(entry.key),
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                for (final reading in entry.value)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      l10n.sensorReadingLine(
                        reading.displayName,
                        reading.type,
                        _formatValue(reading.value),
                        reading.displayUnit,
                        reading.raw,
                      ),
                    ),
                  ),
              ],
          ],
        ),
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
