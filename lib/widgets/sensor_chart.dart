import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/historical_reading.dart';

class SensorStats {
  final double min;
  final double max;
  final double average;

  const SensorStats({
    required this.min,
    required this.max,
    required this.average,
  });

  static SensorStats? fromReadings(List<HistoricalReading> readings) {
    if (readings.isEmpty) {
      return null;
    }
    var minVal = readings.first.value;
    var maxVal = readings.first.value;
    var sum = 0.0;
    for (final reading in readings) {
      if (reading.value < minVal) {
        minVal = reading.value;
      }
      if (reading.value > maxVal) {
        maxVal = reading.value;
      }
      sum += reading.value;
    }
    return SensorStats(
      min: minVal,
      max: maxVal,
      average: sum / readings.length,
    );
  }
}

class SensorChart extends StatelessWidget {
  final String title;
  final String unit;
  final List<HistoricalReading> readings;
  final int days;

  const SensorChart({
    super.key,
    required this.title,
    required this.unit,
    required this.readings,
    required this.days,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final stats = SensorStats.fromReadings(readings);
    final hasEnoughData = readings.length >= 2 &&
        readings.last.timestampMs > readings.first.timestampMs;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (stats != null) ...<Widget>[
              const SizedBox(height: 8),
              _StatsRow(stats: stats, unit: unit),
            ],
            const SizedBox(height: 12),
            if (!hasEnoughData)
              SizedBox(
                height: 120,
                child: Center(
                  child: Text(l10n.notEnoughData),
                ),
              )
            else
              SizedBox(
                height: 180,
                child: _buildLineChart(context, stats!),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLineChart(BuildContext context, SensorStats stats) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final minX = readings.first.timestampMs.toDouble();
    final maxX = readings.last.timestampMs.toDouble();
    final xSpan = maxX - minX;
    final ySpread = stats.max - stats.min;
    final yPadding = ySpread == 0 ? 1.0 : ySpread * 0.15;
    final minY = stats.min - yPadding;
    final maxY = stats.max + yPadding;
    final xInterval = xSpan / 3;

    final spots =
        readings.map((r) => FlSpot(r.timestampMs.toDouble(), r.value)).toList();

    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          getDrawingHorizontalLine: (_) => FlLine(
            color: colorScheme.outlineVariant,
            strokeWidth: 1,
          ),
          getDrawingVerticalLine: (_) => FlLine(
            color: colorScheme.outlineVariant,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 56,
              getTitlesWidget: (value, _) {
                final suffix = unit.isEmpty ? '' : ' $unit';
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    '${_formatValue(value)}$suffix',
                    style: TextStyle(
                      fontSize: 10,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: xInterval,
              getTitlesWidget: (value, _) {
                final dt = DateTime.fromMillisecondsSinceEpoch(
                  value.round(),
                  isUtc: true,
                ).toLocal();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _formatAxisTime(dt, days),
                    style: TextStyle(
                      fontSize: 10,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          enabled: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colorScheme.inverseSurface,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final dt = DateTime.fromMillisecondsSinceEpoch(
                  spot.x.round(),
                  isUtc: true,
                ).toLocal();
                final suffix = unit.isEmpty ? '' : ' $unit';
                return LineTooltipItem(
                  '${_formatValue(spot.y)}$suffix\n${_formatTooltipTime(dt)}',
                  TextStyle(
                    color: colorScheme.onInverseSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: <LineChartBarData>[
          LineChartBarData(
            spots: spots,
            isCurved: false,
            color: colorScheme.primary,
            barWidth: 2.5,
            dotData: FlDotData(show: readings.length <= 24),
            belowBarData: BarAreaData(
              show: true,
              color: colorScheme.primary.withAlpha(isDark ? 45 : 30),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final SensorStats stats;
  final String unit;

  const _StatsRow({
    required this.stats,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final suffix = unit.isEmpty ? '' : ' $unit';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        _StatBadge(
          label: l10n.statMin,
          value: '${_formatValue(stats.min)}$suffix',
        ),
        _StatBadge(
          label: l10n.statAvg,
          value: '${_formatValue(stats.average)}$suffix',
        ),
        _StatBadge(
          label: l10n.statMax,
          value: '${_formatValue(stats.max)}$suffix',
        ),
      ],
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final String value;

  const _StatBadge({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _formatAxisTime(DateTime dt, int days) {
  if (days <= 1) {
    return '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';
  }
  return '${_twoDigits(dt.month)}/${_twoDigits(dt.day)}';
}

String _formatTooltipTime(DateTime dt) {
  return '${dt.year}-${_twoDigits(dt.month)}-${_twoDigits(dt.day)} '
      '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';
}

String _formatValue(double value) {
  final formatted = value.toStringAsFixed(2);
  return formatted.replaceFirst(RegExp(r'\.?0+$'), '');
}
