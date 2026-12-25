import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/gateway_config.dart';

class DiscoveredGateway {
  final String ip;
  final int port;

  const DiscoveredGateway({
    required this.ip,
    this.port = GatewayConfig.defaultPort,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DiscoveredGateway && other.ip == ip && other.port == port);
  }

  @override
  int get hashCode => Object.hash(ip, port);
}

class ScanCancellationToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }
}

bool isPrivateIpv4(String ip) {
  if (!GatewayConfig.isValidIp(ip)) {
    return false;
  }
  final parts = ip.split('.').map(int.parse).toList();
  final a = parts[0];
  final b = parts[1];
  if (a == 10) {
    return true;
  }
  if (a == 172 && b >= 16 && b <= 31) {
    return true;
  }
  if (a == 192 && b == 168) {
    return true;
  }
  return false;
}

String? extractSubnetPrefix(String ip) {
  if (!GatewayConfig.isValidIp(ip)) {
    return null;
  }
  final parts = ip.split('.');
  return '${parts[0]}.${parts[1]}.${parts[2]}';
}

List<String> buildSubnetIps(String localIp, {bool excludeSelf = true}) {
  final prefix = extractSubnetPrefix(localIp);
  if (prefix == null) {
    return <String>[];
  }
  final ips = <String>[];
  for (var host = 1; host <= 254; host++) {
    final candidate = '$prefix.$host';
    if (excludeSelf && candidate == localIp) {
      continue;
    }
    ips.add(candidate);
  }
  return ips;
}

bool isGatewayStatusResponse(int statusCode, String body) {
  if (statusCode != 200) {
    return false;
  }
  final trimmed = body.trim();
  if (trimmed.isEmpty || !trimmed.startsWith('{')) {
    return false;
  }
  try {
    final decoded = jsonDecode(trimmed);
    return decoded is Map<String, dynamic>;
  } on FormatException {
    return false;
  }
}

Future<String?> detectLocalIpv4() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    String? fallbackPrivate;
    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        final ip = address.address;
        if (!isPrivateIpv4(ip)) {
          continue;
        }
        if (ip.startsWith('192.168.')) {
          return ip;
        }
        fallbackPrivate ??= ip;
      }
    }
    return fallbackPrivate;
  } on SocketException {
    return null;
  }
}

Future<List<DiscoveredGateway>> scanSubnet({
  required String localIp,
  int port = GatewayConfig.defaultPort,
  int batchSize = 25,
  Duration timeout = const Duration(milliseconds: 800),
  http.Client? client,
  ScanCancellationToken? cancelToken,
  void Function(int scanned, int total)? onProgress,
  void Function(DiscoveredGateway gateway)? onDiscovered,
}) async {
  final ips = buildSubnetIps(localIp);
  if (ips.isEmpty) {
    return <DiscoveredGateway>[];
  }

  final ownsClient = client == null;
  final httpClient = client ?? http.Client();
  final discovered = <DiscoveredGateway>[];
  var scanned = 0;

  try {
    for (var start = 0; start < ips.length; start += batchSize) {
      if (cancelToken?.isCancelled ?? false) {
        break;
      }
      final end =
          (start + batchSize) > ips.length ? ips.length : start + batchSize;
      final batch = ips.sublist(start, end);

      await Future.wait(
        batch.map((ip) async {
          if (cancelToken?.isCancelled ?? false) {
            return;
          }
          final uri =
              Uri(scheme: 'http', host: ip, port: port, path: '/api/status');
          try {
            final response = await httpClient.get(uri).timeout(timeout);
            if (!(cancelToken?.isCancelled ?? false) &&
                isGatewayStatusResponse(response.statusCode, response.body)) {
              final gateway = DiscoveredGateway(ip: ip, port: port);
              discovered.add(gateway);
              onDiscovered?.call(gateway);
            }
          } on Exception {
            // Unreachable hosts and timeouts are expected during a LAN scan.
          } finally {
            scanned++;
            if (!(cancelToken?.isCancelled ?? false)) {
              onProgress?.call(scanned, ips.length);
            }
          }
        }),
      );
    }
  } finally {
    if (ownsClient) {
      httpClient.close();
    }
  }

  return discovered;
}
