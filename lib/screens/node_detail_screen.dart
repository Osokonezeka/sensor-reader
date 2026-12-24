import 'package:flutter/material.dart';

import '../models/gateway_config.dart';
import '../models/historical_reading.dart';
import '../models/node.dart';
import '../models/node_health.dart';
import '../models/sensor_reading.dart';
import '../services/api_client.dart';
import '../services/history_service.dart';
import '../services/storage_service.dart';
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
    _alias = widget.storageService.loadNodeAliases()[_node.nodeId];
    _loadHistory();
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not load historical readings: $error'),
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
      setState(() {
        _refreshError = result.errorMessage ?? 'Could not refresh node.';
      });
      return;
    }

    final updatedNode = result.node!;
    setState(() {
      _node = updatedNode;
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
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Could not save readings to local history: $error'),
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
    final batteryPct = _node.batteryPercent.round();
    final signalLabel = _signalLabel(_node.signalQuality);

    return Scaffold(
      appBar: AppBar(
        title: Text(_displayName),
        actions: <Widget>[
          IconButton(
            tooltip: 'Edit alias',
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
                title: 'Node & Gateway',
                rows: <(String, String)>[
                  ('Display Name', _displayName),
                  ('Node ID', _node.nodeId),
                  ('Gateway', widget.gateway.name),
                  (
                    'Gateway Address',
                    '${widget.gateway.ip}:${widget.gateway.port}',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _InfoCard(
                title: 'Telemetry',
                rows: <(String, String)>[
                  (
                    'Battery',
                    '${_node.vbatV.toStringAsFixed(2)} V ($batteryPct%)',
                  ),
                  (
                    'Signal (SNR)',
                    '${_formatValue(_node.snrDb)} dB ($signalLabel)',
                  ),
                  ('RSSI', '${_formatValue(_node.rssiDbm)} dBm'),
                  ('Last Refresh', '${_node.ageS}s ago'),
                  ('Sequence (seq)', '${_node.seq}'),
                  ('Updated At', '${_node.updatedAt}'),
                ],
              ),
              const SizedBox(height: 8),
              _SensorsCard(sensors: _node.sensors),
              const SizedBox(height: 8),
              _buildHistorySection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistorySection() {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            'History',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          segments: supportedHistoryDays
              .map(
                (days) => ButtonSegment<int>(
                  value: days,
                  label: Text('${days}D'),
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
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('History storage is not available.'),
            ),
          )
        else if (_isLoadingHistory && _historyBySensor.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_node.sensors.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('No sensors reported by this node.'),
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

  String _signalLabel(SignalQuality quality) {
    switch (quality) {
      case SignalQuality.excellent:
        return 'Excellent';
      case SignalQuality.acceptable:
        return 'Acceptable';
      case SignalQuality.poor:
        return 'Poor';
    }
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final List<(String, String)> rows;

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
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Sensors',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (sensors.isEmpty)
              const Text('No sensors reported by this node.')
            else
              for (final entry in sensors.entries) ...<Widget>[
                Text(
                  'Sensor ID: ${entry.key}',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                for (final reading in entry.value)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '${reading.displayName} (type ${reading.type}): '
                      '${_formatValue(reading.value)} ${reading.displayUnit} '
                      '(raw: ${reading.raw})',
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
    return AlertDialog(
      title: const Text('Edit Node Name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'Custom alias',
          hintText: widget.nodeId,
          helperText: 'Node ID (${widget.nodeId}) never changes.',
        ),
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: <Widget>[
        if (widget.currentAlias.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: const Text('Clear'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

String _formatValue(double value) {
  final formatted = value.toStringAsFixed(2);
  return formatted.replaceFirst(RegExp(r'\.?0+$'), '');
}
