import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/l10n/app_localizations.dart';
import 'package:sensor_reader/models/historical_reading.dart';
import 'package:sensor_reader/widgets/sensor_chart.dart';

HistoricalReading _reading(int hoursAgo, double value) {
  final timestamp = DateTime.utc(2026, 12, 24, 12, 0).subtract(
    Duration(hours: hoursAgo),
  );
  return HistoricalReading(
    gatewayId: 'gw-1',
    nodeId: 'G0zwXV',
    sensorId: 's1',
    type: 106,
    value: value,
    unit: '°C',
    timestampMs: timestamp.millisecondsSinceEpoch,
  );
}

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );
  }

  group('SensorChart', () {
    testWidgets('shows empty state when readings list is empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const SensorChart(
            title: 'DS18B20 (s1)',
            unit: '°C',
            readings: <HistoricalReading>[],
            days: 1,
          ),
        ),
      );

      expect(find.text('Not enough data yet'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
    });

    testWidgets('handles single-point readings gracefully', (tester) async {
      await tester.pumpWidget(
        wrap(
          SensorChart(
            title: 'DS18B20 (s1)',
            unit: '°C',
            readings: <HistoricalReading>[_reading(1, 21.5)],
            days: 1,
          ),
        ),
      );

      expect(find.text('Not enough data yet'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
      expect(find.text('21.5 °C'), findsNWidgets(3));
    });

    testWidgets('renders LineChart and min/avg/max for multiple readings', (
      tester,
    ) async {
      final readings = <HistoricalReading>[
        _reading(12, 10.0),
        _reading(6, 20.0),
        _reading(1, 30.0),
      ];

      await tester.pumpWidget(
        wrap(
          SensorChart(
            title: 'DS18B20 (s1)',
            unit: '°C',
            readings: readings,
            days: 1,
          ),
        ),
      );

      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('10 °C'), findsWidgets);
      expect(find.text('20 °C'), findsWidgets);
      expect(find.text('30 °C'), findsWidgets);
    });

    testWidgets('renders flat readings without crashing', (tester) async {
      final readings = <HistoricalReading>[
        _reading(6, 22.0),
        _reading(1, 22.0),
      ];

      await tester.pumpWidget(
        wrap(
          SensorChart(
            title: 'DS18B20 (s1)',
            unit: '°C',
            readings: readings,
            days: 1,
          ),
        ),
      );

      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('22 °C'), findsWidgets);
    });
  });
}
