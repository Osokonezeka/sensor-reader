const double batteryMinVoltage = 3.5;
const double batteryMaxVoltage = 4.2;
const double batteryLowThresholdPercent = 20.0;
const double batteryHighThresholdPercent = 50.0;
const double snrMinAcceptableDb = 7.0;
const double snrExcellentDb = 15.0;

enum BatteryLevel {
  high,
  medium,
  low,
}

enum SignalQuality {
  excellent,
  acceptable,
  poor,
}

double calculateBatteryPercent(double vbatV) {
  final normalized =
      (vbatV - batteryMinVoltage) / (batteryMaxVoltage - batteryMinVoltage);
  return (normalized * 100.0).clamp(0.0, 100.0);
}

BatteryLevel classifyBatteryLevel(double percent) {
  if (percent > batteryHighThresholdPercent) {
    return BatteryLevel.high;
  }
  if (percent >= batteryLowThresholdPercent) {
    return BatteryLevel.medium;
  }
  return BatteryLevel.low;
}

SignalQuality classifySignalQuality(double snrDb) {
  if (snrDb >= snrExcellentDb) {
    return SignalQuality.excellent;
  }
  if (snrDb >= snrMinAcceptableDb) {
    return SignalQuality.acceptable;
  }
  return SignalQuality.poor;
}
