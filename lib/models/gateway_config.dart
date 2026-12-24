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

  String get baseUrl => 'http://$ip:$port';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'ip': ip,
      'port': port,
    };
  }

  factory GatewayConfig.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    if (rawId is! String) {
      throw const FormatException('Gateway "id" must be a string.');
    }

    final rawName = json['name'];
    if (rawName is! String) {
      throw const FormatException('Gateway "name" must be a string.');
    }

    final rawIp = json['ip'];
    if (rawIp is! String) {
      throw const FormatException('Gateway "ip" must be a string.');
    }

    final rawPort = json['port'];
    if (rawPort != null && rawPort is! int) {
      throw const FormatException('Gateway "port" must be an integer.');
    }

    return GatewayConfig(
      id: rawId,
      name: rawName,
      ip: rawIp,
      port: rawPort is int ? rawPort : defaultPort,
    );
  }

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
