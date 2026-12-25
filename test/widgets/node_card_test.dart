import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/l10n/app_localizations.dart';
import 'package:sensor_reader/models/historical_reading.dart';
import 'package:sensor_reader/models/node.dart';
import 'package:sensor_reader/models/sensor_reading.dart';
import 'package:sensor_reader/models/trend.dart';
import 'package:sensor_reader/widgets/mini_sparkline.dart';
import 'package:sensor_reader/widgets/node_card.dart';

const Node _sampleNode = Node(
  nodeId: 'N1',
  ageS: 5,
  seq: 1,
  rssiDbm: -70,
  updatedAt: 100,
  vbatV: 4.0,
  snrDb: 12,
  sensors: <String, List<SensorReading>>{
    's1': <SensorReading>[
      SensorReading(unit: '°C', type: 101, raw: 0, value: 62.5),
      SensorReading(unit: '%RH', type: 102, raw: 0, value: 40),
    ],
  },
);

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  final base = DateTime.utc(2026, 1, 1, 12, 0);
  final sparklineData = <HistoricalReading>[
    HistoricalReading(
      gatewayId: 'gw-1',
      nodeId: 'N1',
      sensorId: 's1',
      type: 101,
      value: 60.0,
      unit: '°C',
      timestampMs: base.millisecondsSinceEpoch,
    ),
    HistoricalReading(
      gatewayId: 'gw-1',
      nodeId: 'N1',
      sensorId: 's1',
      type: 101,
      value: 62.5,
      unit: '°C',
      timestampMs: base.add(const Duration(minutes: 20)).millisecondsSinceEpoch,
    ),
  ];

  testWidgets('displays rising, falling, and stable trend icons on primary', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const NodeCard(
          node: _sampleNode,
          gatewayName: 'Home',
          primaryTrend: TrendDirection.rising,
        ),
      ),
    );
    expect(find.byIcon(Icons.north_east), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const NodeCard(
          node: _sampleNode,
          gatewayName: 'Home',
          primaryTrend: TrendDirection.falling,
        ),
      ),
    );
    expect(find.byIcon(Icons.south_east), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const NodeCard(
          node: _sampleNode,
          gatewayName: 'Home',
          primaryTrend: TrendDirection.stable,
        ),
      ),
    );
    expect(find.byIcon(Icons.east), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const NodeCard(
          node: _sampleNode,
          gatewayName: 'Home',
        ),
      ),
    );
    expect(find.byIcon(Icons.north_east), findsNothing);
    expect(find.byIcon(Icons.south_east), findsNothing);
    expect(find.byIcon(Icons.east), findsNothing);
  });

  testWidgets('shows MiniSparkline only when at least 2 readings exist', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        NodeCard(
          node: _sampleNode,
          gatewayName: 'Home',
          sparklineReadings: <HistoricalReading>[sparklineData.first],
        ),
      ),
    );
    expect(find.byType(MiniSparkline), findsNothing);

    await tester.pumpWidget(
      _wrap(
        NodeCard(
          node: _sampleNode,
          gatewayName: 'Home',
          primaryTrend: TrendDirection.rising,
          sparklineReadings: sparklineData,
        ),
      ),
    );
    expect(find.byType(MiniSparkline), findsOneWidget);
  });
}
