import 'package:flutter/material.dart';

import '../models/historical_reading.dart';

class MiniSparkline extends StatelessWidget {
  static const Duration maxGapDuration = Duration(minutes: 30);

  final List<HistoricalReading> readings;
  final double height;
  final Color? color;

  const MiniSparkline({
    super.key,
    required this.readings,
    this.height = 30,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (readings.length < 2) {
      return const SizedBox.shrink();
    }

    final lineColor = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _MiniSparklinePainter(
          readings: readings,
          lineColor: lineColor,
        ),
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  final List<HistoricalReading> readings;
  final Color lineColor;

  _MiniSparklinePainter({
    required this.readings,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (readings.length < 2 || size.width <= 0 || size.height <= 0) {
      return;
    }

    final sorted = readings.toList()
      ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    final minTime = sorted.first.timestampMs;
    final maxTime = sorted.last.timestampMs;
    final timeSpan = (maxTime - minTime).toDouble();

    var minValue = sorted.first.value;
    var maxValue = sorted.first.value;
    for (final reading in sorted) {
      if (reading.value < minValue) minValue = reading.value;
      if (reading.value > maxValue) maxValue = reading.value;
    }
    final valueSpan = maxValue - minValue;
    const verticalPad = 3.0;
    final drawableHeight =
        (size.height - verticalPad * 2).clamp(1.0, size.height);

    Offset toOffset(HistoricalReading r, int index) {
      final dx = timeSpan == 0
          ? (index / (sorted.length - 1)) * size.width
          : ((r.timestampMs - minTime) / timeSpan) * size.width;
      final normalizedY =
          valueSpan == 0 ? 0.5 : (r.value - minValue) / valueSpan;
      final dy = verticalPad + (1.0 - normalizedY) * drawableHeight;
      return Offset(dx, dy);
    }

    final segments = <List<Offset>>[];
    var current = <Offset>[];
    for (var i = 0; i < sorted.length; i++) {
      final point = toOffset(sorted[i], i);
      if (i > 0) {
        final gapMs = sorted[i].timestampMs - sorted[i - 1].timestampMs;
        if (gapMs > MiniSparkline.maxGapDuration.inMilliseconds) {
          if (current.isNotEmpty) {
            segments.add(current);
          }
          current = <Offset>[];
        }
      }
      current.add(point);
    }
    if (current.isNotEmpty) {
      segments.add(current);
    }

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final fillPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final dotPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    for (final segment in segments) {
      if (segment.length == 1) {
        canvas.drawCircle(segment.first, 2.0, dotPaint);
        continue;
      }

      final linePath = Path()..moveTo(segment.first.dx, segment.first.dy);
      for (var i = 1; i < segment.length; i++) {
        linePath.lineTo(segment[i].dx, segment[i].dy);
      }

      final fillPath = Path.from(linePath)
        ..lineTo(segment.last.dx, size.height)
        ..lineTo(segment.first.dx, size.height)
        ..close();

      canvas.drawPath(fillPath, fillPaint);
      canvas.drawPath(linePath, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter oldDelegate) {
    return oldDelegate.lineColor != lineColor ||
        oldDelegate.readings != readings;
  }
}
