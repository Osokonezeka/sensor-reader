import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/historical_reading.dart';
import '../models/node.dart';
import '../models/node_health.dart';
import '../models/sensor_reading.dart';
import '../models/trend.dart';
import 'health_colors.dart';
import 'mini_sparkline.dart';

class NodeCard extends StatelessWidget {
  static const Set<String> _primaryUnits = <String>{'°C', '%RH', 'hPa'};
  static const double _staleOpacity = 0.6;

  final Node node;
  final String gatewayName;
  final String? alias;
  final bool isStale;
  final DateTime? lastSuccessAt;
  final bool isLocked;
  final VoidCallback? onToggleLock;
  final TrendDirection? primaryTrend;
  final List<HistoricalReading> sparklineReadings;
  final VoidCallback? onTap;

  const NodeCard({
    super.key,
    required this.node,
    required this.gatewayName,
    this.alias,
    this.isStale = false,
    this.lastSuccessAt,
    this.isLocked = false,
    this.onToggleLock,
    this.primaryTrend,
    this.sparklineReadings = const <HistoricalReading>[],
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
    final isDark = theme.brightness == Brightness.dark;
    final primaryReadings = _extractPrimaryReadings();
    final primaryRef = findPrimarySensor(node);
    final batteryPct = node.batteryPercent.round();
    final batteryColor = batteryColorFor(
      classifyBatteryLevel(node.batteryPercent),
      isDark: isDark,
    );
    final signalColor = signalColorFor(node.signalQuality, isDark: isDark);
    final ageLabel = isStale
        ? _formatStaleLabel(l10n, lastSuccessAt)
        : _formatAge(l10n, node.ageS);

    return Opacity(
      opacity: isStale ? _staleOpacity : 1.0,
      child: Card(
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
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          ageLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isStale
                                ? theme.colorScheme.error
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight:
                                isStale ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                        if (onToggleLock != null) ...<Widget>[
                          const SizedBox(width: 2),
                          SizedBox(
                            width: 30,
                            height: 30,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              tooltip: isLocked
                                  ? l10n.unpinNodeTooltip
                                  : l10n.pinNodeTooltip,
                              icon: Icon(
                                isLocked
                                    ? Icons.push_pin
                                    : Icons.push_pin_outlined,
                                size: 17,
                                color: isLocked
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              onPressed: onToggleLock,
                            ),
                          ),
                        ],
                      ],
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
                else ...<Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: primaryReadings
                        .map(
                          (reading) => _ReadingHighlight(
                            reading: reading,
                            trend: identical(reading, primaryRef?.reading)
                                ? primaryTrend
                                : null,
                          ),
                        )
                        .toList(),
                  ),
                  if (sparklineReadings.length >= 2) ...<Widget>[
                    const SizedBox(height: 10),
                    MiniSparkline(readings: sparklineReadings),
                  ],
                ],
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Icon(
                      batteryIconFor(batteryPct),
                      size: 18,
                      color: batteryColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$batteryPct%',
                      style: TextStyle(color: batteryColor),
                    ),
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
      ),
    );
  }

  String _formatStaleLabel(AppLocalizations l10n, DateTime? timestamp) {
    if (timestamp == null) {
      return l10n.staleLabel;
    }
    final elapsedSeconds = DateTime.now().difference(timestamp).inSeconds;
    final clampedSeconds = elapsedSeconds < 0 ? 0 : elapsedSeconds;
    return l10n.staleAge(_formatAge(l10n, clampedSeconds));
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
  final TrendDirection? trend;

  const _ReadingHighlight({
    required this.reading,
    this.trend,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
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
          if (trend != null) ...<Widget>[
            const SizedBox(width: 4),
            Icon(
              _trendIcon(trend!),
              size: 16,
              color: _trendColor(trend!, theme.colorScheme, isDark: isDark),
            ),
          ],
        ],
      ),
    );
  }

  IconData _trendIcon(TrendDirection direction) {
    switch (direction) {
      case TrendDirection.rising:
        return Icons.north_east;
      case TrendDirection.falling:
        return Icons.south_east;
      case TrendDirection.stable:
        return Icons.east;
    }
  }

  Color _trendColor(
    TrendDirection direction,
    ColorScheme colorScheme, {
    required bool isDark,
  }) {
    switch (direction) {
      case TrendDirection.rising:
        return isDark ? Colors.orangeAccent : Colors.deepOrange;
      case TrendDirection.falling:
        return isDark ? Colors.lightBlueAccent : Colors.blue;
      case TrendDirection.stable:
        return colorScheme.onSurfaceVariant;
    }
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
