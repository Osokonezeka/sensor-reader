import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/node.dart';
import '../models/node_health.dart';
import '../models/sensor_reading.dart';

class NodeCard extends StatelessWidget {
  static const Set<String> _primaryUnits = <String>{'°C', '%RH', 'hPa'};

  final Node node;
  final String gatewayName;
  final String? alias;
  final VoidCallback? onTap;

  const NodeCard({
    super.key,
    required this.node,
    required this.gatewayName,
    this.alias,
    this.onTap,
  });

  String get _displayName {
    final trimmed = alias?.trim() ?? '';
    return trimmed.isNotEmpty ? trimmed : node.nodeId;
  }

  List<SensorReading> _extractPrimaryReadings() {
    final readings = <SensorReading>[];
    for (final sensorReadings in node.sensors.values) {
      for (final reading in sensorReadings) {
        if (_primaryUnits.contains(reading.displayUnit)) {
          readings.add(reading);
        }
      }
    }
    return readings;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primaryReadings = _extractPrimaryReadings();
    final batteryPct = node.batteryPercent.round();
    final signalColor = _signalColor(
      node.signalQuality,
      theme.brightness == Brightness.dark,
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _displayName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          gatewayName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatAge(l10n, node.ageS),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (primaryReadings.isEmpty)
                Text(
                  l10n.noPrimaryReadings,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: primaryReadings
                      .map((reading) => _ReadingHighlight(reading: reading))
                      .toList(),
                ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Icon(_batteryIcon(batteryPct), size: 18),
                  const SizedBox(width: 4),
                  Text('$batteryPct%'),
                  const SizedBox(width: 16),
                  Icon(
                    Icons.signal_cellular_alt,
                    size: 18,
                    color: signalColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${_formatValue(node.snrDb)} dB',
                    style: TextStyle(color: signalColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _batteryIcon(int percent) {
    if (percent >= 80) {
      return Icons.battery_full;
    }
    if (percent >= 35) {
      return Icons.battery_4_bar;
    }
    return Icons.battery_alert;
  }

  Color _signalColor(SignalQuality quality, bool isDark) {
    switch (quality) {
      case SignalQuality.excellent:
        return isDark ? Colors.green.shade300 : Colors.green.shade700;
      case SignalQuality.acceptable:
        return isDark ? Colors.orange.shade300 : Colors.orange.shade800;
      case SignalQuality.poor:
        return isDark ? Colors.red.shade300 : Colors.red.shade700;
    }
  }

  String _formatAge(AppLocalizations l10n, int ageSeconds) {
    if (ageSeconds < 60) {
      return l10n.ageSeconds(ageSeconds);
    }
    if (ageSeconds < 3600) {
      final minutes = ageSeconds ~/ 60;
      final seconds = ageSeconds % 60;
      return seconds == 0
          ? l10n.ageMinutes(minutes)
          : l10n.ageMinutesSeconds(minutes, seconds);
    }
    final hours = ageSeconds ~/ 3600;
    return l10n.ageHours(hours);
  }
}

class _ReadingHighlight extends StatelessWidget {
  final SensorReading reading;

  const _ReadingHighlight({required this.reading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = reading.displayUnit;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(_readingIcon(unit), size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            '${_formatValue(reading.value)} $unit',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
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

String _formatValue(double value) {
  final formatted = value.toStringAsFixed(2);
  return formatted.replaceFirst(RegExp(r'\.?0+$'), '');
}
