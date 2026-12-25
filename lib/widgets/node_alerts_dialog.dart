import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/alert_rule.dart';
import '../models/node.dart';
import '../models/sensor_reading.dart';

class _SensorEntry {
  final String key;
  final String sensorId;
  final SensorReading reading;

  const _SensorEntry({
    required this.key,
    required this.sensorId,
    required this.reading,
  });
}

class NodeAlertsDialog extends StatefulWidget {
  final Node node;
  final NodeAlertRule? initialRule;

  const NodeAlertsDialog({
    super.key,
    required this.node,
    this.initialRule,
  });

  @override
  State<NodeAlertsDialog> createState() => _NodeAlertsDialogState();
}

class _NodeAlertsDialogState extends State<NodeAlertsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _batteryController;
  late final List<_SensorEntry> _sensorEntries;
  late final Map<String, TextEditingController> _minControllers;
  late final Map<String, TextEditingController> _maxControllers;
  final Map<String, String> _rangeErrors = <String, String>{};

  @override
  void initState() {
    super.initState();
    final initialRule = widget.initialRule;
    _batteryController = TextEditingController(
      text: _formatInitial(initialRule?.lowBatteryPercent),
    );

    final seen = <String>{};
    _sensorEntries = <_SensorEntry>[];
    _minControllers = <String, TextEditingController>{};
    _maxControllers = <String, TextEditingController>{};

    widget.node.sensors.forEach((sensorId, readings) {
      for (final reading in readings) {
        final key = NodeAlertRule.sensorKey(sensorId, reading.type);
        if (!seen.add(key)) {
          continue;
        }
        final threshold = initialRule?.sensors[key];
        _sensorEntries.add(
          _SensorEntry(
            key: key,
            sensorId: sensorId,
            reading: reading,
          ),
        );
        _minControllers[key] = TextEditingController(
          text: _formatInitial(threshold?.min),
        );
        _maxControllers[key] = TextEditingController(
          text: _formatInitial(threshold?.max),
        );
      }
    });
  }

  @override
  void dispose() {
    _batteryController.dispose();
    for (final controller in _minControllers.values) {
      controller.dispose();
    }
    for (final controller in _maxControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _parseOptionalNumber(String text) {
    final normalized = text.trim().replaceAll(',', '.');
    if (normalized.isEmpty) {
      return null;
    }
    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite) {
      return null;
    }
    return parsed;
  }

  String? _validateBattery(String? value, AppLocalizations l10n) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    final parsed = _parseOptionalNumber(trimmed);
    if (parsed == null || parsed < 1 || parsed > 100) {
      return l10n.lowBatteryValidationError;
    }
    return null;
  }

  String? _validateOptionalNumber(String? value, AppLocalizations l10n) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (_parseOptionalNumber(trimmed) == null) {
      return l10n.invalidNumberError;
    }
    return null;
  }

  void _save() {
    final l10n = AppLocalizations.of(context);
    final formValid = _formKey.currentState?.validate() ?? false;
    final nextRangeErrors = <String, String>{};
    final sensors = <String, SensorThreshold>{};

    for (final entry in _sensorEntries) {
      final minVal = _parseOptionalNumber(_minControllers[entry.key]!.text);
      final maxVal = _parseOptionalNumber(_maxControllers[entry.key]!.text);
      if (minVal != null && maxVal != null && minVal > maxVal) {
        nextRangeErrors[entry.key] = l10n.minGreaterThanMaxError;
        continue;
      }
      if (minVal != null || maxVal != null) {
        sensors[entry.key] = SensorThreshold(min: minVal, max: maxVal);
      }
    }

    setState(() {
      _rangeErrors
        ..clear()
        ..addAll(nextRangeErrors);
    });

    if (!formValid || nextRangeErrors.isNotEmpty) {
      return;
    }

    final rule = NodeAlertRule(
      nodeId: widget.node.nodeId,
      lowBatteryPercent: _parseOptionalNumber(_batteryController.text),
      sensors: sensors,
    );
    Navigator.of(context).pop(rule);
  }

  void _clearAll() {
    Navigator.of(context).pop(NodeAlertRule(nodeId: widget.node.nodeId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final hasExisting =
        widget.initialRule != null && !widget.initialRule!.isEmpty;

    return AlertDialog(
      title: Text(l10n.alertsTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextFormField(
                  controller: _batteryController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.lowBatteryThresholdLabel,
                    prefixIcon: const Icon(Icons.battery_alert_outlined),
                  ),
                  validator: (value) => _validateBattery(value, l10n),
                ),
                for (final entry in _sensorEntries) ...<Widget>[
                  const SizedBox(height: 16),
                  Text(
                    '${entry.reading.displayName} (${entry.sensorId})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: TextFormField(
                          controller: _minControllers[entry.key],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n
                                .minThresholdLabel(entry.reading.displayUnit),
                          ),
                          validator: (value) =>
                              _validateOptionalNumber(value, l10n),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _maxControllers[entry.key],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n
                                .maxThresholdLabel(entry.reading.displayUnit),
                          ),
                          validator: (value) =>
                              _validateOptionalNumber(value, l10n),
                        ),
                      ),
                    ],
                  ),
                  if (_rangeErrors[entry.key] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _rangeErrors[entry.key]!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        if (hasExisting)
          TextButton(
            onPressed: _clearAll,
            child: Text(l10n.clearAll),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

String _formatInitial(double? value) {
  if (value == null) {
    return '';
  }
  final formatted = value.toString();
  return formatted.replaceFirst(RegExp(r'\.0$'), '');
}
