import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/gateway_config.dart';

void main() {
  group('GatewayConfig', () {
    test('uses port 80 by default', () {
      const config = GatewayConfig(
        id: 'gw-1',
        name: 'Living Room',
        ip: '192.168.1.10',
      );

      expect(config.port, 80);
      expect(config.isValid, isTrue);
    });

    test('validates valid IPv4 addresses', () {
      const validIps = <String>[
        '0.0.0.0',
        '127.0.0.1',
        '10.0.2.2',
        '192.168.1.100',
        '255.255.255.255',
      ];

      for (final ip in validIps) {
        expect(GatewayConfig.isValidIp(ip), isTrue, reason: ip);
      }
    });

    test('rejects invalid IPv4 addresses', () {
      const invalidIps = <String>[
        '',
        '192.168.1',
        '192.168.1.1.1',
        '256.0.0.1',
        '192.168.01.1',
        '192.168.a.1',
        '-1.0.0.1',
        ' 192.168.1.1',
        '192.168.1.1 ',
        '192.168.1.1.',
      ];

      for (final ip in invalidIps) {
        expect(GatewayConfig.isValidIp(ip), isFalse, reason: ip);
      }
    });

    test('validates port boundaries', () {
      expect(GatewayConfig.isValidPort(1), isTrue);
      expect(GatewayConfig.isValidPort(80), isTrue);
      expect(GatewayConfig.isValidPort(65535), isTrue);

      expect(GatewayConfig.isValidPort(0), isFalse);
      expect(GatewayConfig.isValidPort(-1), isFalse);
      expect(GatewayConfig.isValidPort(65536), isFalse);
    });

    test('computes overall validity from ip and port', () {
      const badIp = GatewayConfig(
        id: 'gw-2',
        name: 'Bad IP',
        ip: '999.168.1.1',
        port: 8080,
      );
      const badPort = GatewayConfig(
        id: 'gw-3',
        name: 'Bad Port',
        ip: '192.168.1.2',
        port: 0,
      );

      expect(badIp.hasValidIp, isFalse);
      expect(badIp.hasValidPort, isTrue);
      expect(badIp.isValid, isFalse);

      expect(badPort.hasValidIp, isTrue);
      expect(badPort.hasValidPort, isFalse);
      expect(badPort.isValid, isFalse);
    });
  });
}
