class GatewayConfig {
  static const int defaultPort = 80;
  static const int minPort = 1;
  static const int maxPort = 65535;
  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

  final String id;
  final String name;
  final String ip;
  final int port;

  const GatewayConfig({
    required this.id,
    required this.name,
    required this.ip,
    this.port = defaultPort,
  });

  bool get hasValidIp => isValidIp(ip);

  bool get hasValidPort => isValidPort(port);

  bool get isValid => hasValidIp && hasValidPort;

  static bool isValidIp(String value) {
    final parts = value.split('.');
    if (parts.length != 4) {
      return false;
    }

    for (final part in parts) {
      if (!_digitsOnly.hasMatch(part)) {
        return false;
      }
      if (part.length > 1 && part.startsWith('0')) {
        return false;
      }
      final octet = int.tryParse(part);
      if (octet == null || octet < 0 || octet > 255) {
        return false;
      }
    }

    return true;
  }

  static bool isValidPort(int value) {
    return value >= minPort && value <= maxPort;
  }
}
