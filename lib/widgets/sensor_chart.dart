import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/historical_reading.dart';

const Duration chartGapThreshold = Duration(minutes: 30);

class AxisBounds {
  final double minY;
  final double maxY;
  final double interval;

  const AxisBounds({
    required this.minY,
    required this.maxY,
    required this.interval,
  });
}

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

List<FlSpot> buildChartSpots(
  List<HistoricalReading> readings, {
  Duration gapThreshold = chartGapThreshold,
}) {
  if (readings.isEmpty) {
    return const <FlSpot>[];
  }
  final thresholdMs = gapThreshold.inMilliseconds;
  final spots = <FlSpot>[];
  for (var i = 0; i < readings.length; i++) {
    final current = readings[i];
    if (i > 0 &&
        current.timestampMs - readings[i - 1].timestampMs > thresholdMs) {
      spots.add(FlSpot.nullSpot);
    }
    spots.add(FlSpot(current.timestampMs.toDouble(), current.value));
  }
  return spots;
}

AxisBounds computeNiceYBounds(double dataMin, double dataMax) {
  final rawRange = dataMax - dataMin;
  if (rawRange <= 0) {
    final center = dataMin.roundToDouble();
    return AxisBounds(minY: center - 2, maxY: center + 2, interval: 1);
  }

  final paddedRange = rawRange * 1.25;
  final step = _niceStep(paddedRange / 4);
  final pad = rawRange * 0.125;
  var minY = ((dataMin - pad) / step).floorToDouble() * step;
  var maxY = ((dataMax + pad) / step).ceilToDouble() * step;
  if (minY == maxY) {
    minY -= step;
    maxY += step;
  }
  return AxisBounds(minY: minY, maxY: maxY, interval: step);
}

double _niceStep(double rawStep) {
  final exponent = (math.log(rawStep) / math.ln10).floor();
  final magnitude = math.pow(10, exponent).toDouble();
  final normalized = rawStep / magnitude;
  if (normalized <= 1) {
    return magnitude;
  }
  if (normalized <= 2) {
    return 2 * magnitude;
  }
  if (normalized <= 5) {
    return 5 * magnitude;
  }
  return 10 * magnitude;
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
    final bounds = computeNiceYBounds(stats.min, stats.max);
    final xInterval = xSpan / 3;
    final xEdgeTolerance = xInterval * 0.25;
    final spots = buildChartSpots(readings);

    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: bounds.minY,
        maxY: bounds.maxY,
        gridData: FlGridData(
          show: true,
          horizontalInterval: bounds.interval,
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
              reservedSize: 60,
              interval: bounds.interval,
              getTitlesWidget: (value, meta) {
                final isEdge = (value - meta.min).abs() < 1e-6 ||
                    (value - meta.max).abs() < 1e-6;
                if (isEdge) {
                  return const SizedBox.shrink();
                }
                final suffix = unit.isEmpty ? '' : ' $unit';
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    '${_formatValue(value)}$suffix',
                    style: TextStyle(
                      fontSize: 10,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    softWrap: false,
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
              getTitlesWidget: (value, meta) {
                final isEdge = (value - meta.min).abs() < xEdgeTolerance ||
                    (value - meta.max).abs() < xEdgeTolerance;
                if (isEdge) {
                  return const SizedBox.shrink();
                }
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
                    maxLines: 1,
                    softWrap: false,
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
            dotData: FlDotData(
              show: true,
              checkToShowDot: (spot, barData) {
                if (readings.length <= 24) {
                  return true;
                }
                final idx = barData.spots.indexOf(spot);
                if (idx == -1) {
                  return false;
                }
                final prevNull =
                    idx == 0 || barData.spots[idx - 1] == FlSpot.nullSpot;
                final nextNull = idx == barData.spots.length - 1 ||
                    barData.spots[idx + 1] == FlSpot.nullSpot;
                return prevNull && nextNull;
              },
            ),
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
