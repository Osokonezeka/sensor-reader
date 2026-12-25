import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:sensor_reader/services/network_scanner.dart';

void main() {
  group('isPrivateIpv4', () {
    test('accepts RFC 1918 private IPv4 addresses', () {
      expect(isPrivateIpv4('192.168.1.10'), isTrue);
      expect(isPrivateIpv4('10.0.0.5'), isTrue);
      expect(isPrivateIpv4('172.16.0.1'), isTrue);
      expect(isPrivateIpv4('172.31.255.254'), isTrue);
    });

    test('rejects loopback, link-local, public, and invalid addresses', () {
      expect(isPrivateIpv4('127.0.0.1'), isFalse);
      expect(isPrivateIpv4('169.254.1.1'), isFalse);
      expect(isPrivateIpv4('8.8.8.8'), isFalse);
      expect(isPrivateIpv4('172.15.0.1'), isFalse);
      expect(isPrivateIpv4('172.32.0.1'), isFalse);
      expect(isPrivateIpv4('not-an-ip'), isFalse);
    });
  });

  group('buildSubnetIps', () {
    test('generates /24 hosts 1..254 excluding self by default', () {
      final ips = buildSubnetIps('192.168.1.42');
      expect(ips, hasLength(253));
      expect(ips.first, '192.168.1.1');
      expect(ips.last, '192.168.1.254');
      expect(ips.contains('192.168.1.42'), isFalse);
      expect(ips.contains('192.168.1.0'), isFalse);
      expect(ips.contains('192.168.1.255'), isFalse);
    });

    test('includes self when excludeSelf is false', () {
      final ips = buildSubnetIps('192.168.1.42', excludeSelf: false);
      expect(ips, hasLength(254));
      expect(ips.contains('192.168.1.42'), isTrue);
    });

    test('returns empty list for invalid IPv4 input', () {
      expect(buildSubnetIps('invalid'), isEmpty);
      expect(extractSubnetPrefix('invalid'), isNull);
    });
  });

  group('isGatewayStatusResponse', () {
    test('accepts HTTP 200 with valid JSON object body', () {
      expect(isGatewayStatusResponse(200, '{"ok": true}'), isTrue);
      expect(isGatewayStatusResponse(200, '  {"nodes": 2}  '), isTrue);
    });

    test('rejects non-200, HTML, plain text, arrays, and invalid JSON', () {
      expect(isGatewayStatusResponse(404, '{"ok": true}'), isFalse);
      expect(isGatewayStatusResponse(500, '{"ok": false}'), isFalse);
      expect(isGatewayStatusResponse(200, '<html>router</html>'), isFalse);
      expect(isGatewayStatusResponse(200, 'OK'), isFalse);
      expect(isGatewayStatusResponse(200, '[1, 2, 3]'), isFalse);
      expect(isGatewayStatusResponse(200, '{broken'), isFalse);
      expect(isGatewayStatusResponse(200, ''), isFalse);
    });
  });

  group('scanSubnet', () {
    test('discovers matching gateways and filters out non-gateway hosts',
        () async {
      final client = MockClient((request) async {
        if (request.url.host == '192.168.1.10' ||
            request.url.host == '192.168.1.25') {
          return http.Response('{"status": "ok"}', 200);
        }
        if (request.url.host == '192.168.1.1') {
          return http.Response('<html>Router Admin</html>', 200);
        }
        return http.Response('not found', 404);
      });

      final found = <DiscoveredGateway>[];
      var lastScanned = 0;
      var reportedTotal = 0;

      final result = await scanSubnet(
        localIp: '192.168.1.50',
        batchSize: 30,
        client: client,
        onProgress: (scanned, total) {
          lastScanned = scanned;
          reportedTotal = total;
        },
        onDiscovered: found.add,
      );

      expect(
        result,
        containsAll(<DiscoveredGateway>[
          const DiscoveredGateway(ip: '192.168.1.10', port: 80),
          const DiscoveredGateway(ip: '192.168.1.25', port: 80),
        ]),
      );
      expect(result, hasLength(2));
      expect(found, hasLength(2));
      expect(lastScanned, 253);
      expect(reportedTotal, 253);
    });

    test('stops scanning when cancelled', () async {
      var requests = 0;
      final token = ScanCancellationToken();
      final client = MockClient((_) async {
        requests++;
        if (requests == 5) {
          token.cancel();
        }
        return http.Response('not found', 404);
      });

      final result = await scanSubnet(
        localIp: '192.168.1.50',
        batchSize: 10,
        client: client,
        cancelToken: token,
      );

      expect(result, isEmpty);
      expect(requests, lessThan(253));
    });
  });
}
