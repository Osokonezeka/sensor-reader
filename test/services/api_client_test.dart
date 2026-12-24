import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:sensor_reader/models/gateway_config.dart';
import 'package:sensor_reader/services/api_client.dart';

void main() {
  const gateway = GatewayConfig(
    id: 'gw-1',
    name: 'Home',
    ip: '192.168.1.50',
    port: 8080,
  );

  group('ApiClient.checkStatus', () {
    test('has a default 4-second timeout', () {
      final client = ApiClient(
        client: MockClient((_) async => http.Response('ok', 200)),
      );

      expect(client.timeout, const Duration(seconds: 4));
    });

    test('returns online on HTTP 200 from /api/status', () async {
      Uri? requestedUri;
      final client = ApiClient(
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response('{"status":"ok"}', 200);
        }),
      );

      final result = await client.checkStatus(gateway);

      expect(
        requestedUri.toString(),
        'http://192.168.1.50:8080/api/status',
      );
      expect(result.isOnline, isTrue);
      expect(result.statusCode, 200);
    });

    test('returns offline on non-200 HTTP response', () async {
      final client = ApiClient(
        client: MockClient((_) async => http.Response('unavailable', 503)),
      );

      final result = await client.checkStatus(gateway);

      expect(result.isOnline, isFalse);
      expect(result.statusCode, 503);
      expect(result.message, contains('503'));
    });

    test('returns offline when request times out', () async {
      final client = ApiClient(
        timeout: const Duration(milliseconds: 50),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('late', 200);
        }),
      );

      final result = await client.checkStatus(gateway);

      expect(result.isOnline, isFalse);
      expect(result.message.toLowerCase(), contains('timed out'));
    });

    test('returns offline on SocketException', () async {
      final client = ApiClient(
        client: MockClient((_) async {
          throw const SocketException('Connection refused');
        }),
      );

      final result = await client.checkStatus(gateway);

      expect(result.isOnline, isFalse);
      expect(result.message, contains('192.168.1.50:8080'));
    });

    test('returns offline on http.ClientException', () async {
      final client = ApiClient(
        client: MockClient((_) async {
          throw http.ClientException('Network down');
        }),
      );

      final result = await client.checkStatus(gateway);

      expect(result.isOnline, isFalse);
      expect(result.message, contains('Network down'));
    });

    test('rejects invalid gateway config without sending a request', () async {
      var called = false;
      final client = ApiClient(
        client: MockClient((_) async {
          called = true;
          return http.Response('ok', 200);
        }),
      );
      const invalidGateway = GatewayConfig(
        id: 'gw-bad',
        name: 'Invalid',
        ip: '999.0.0.1',
        port: 80,
      );

      final result = await client.checkStatus(invalidGateway);

      expect(called, isFalse);
      expect(result.isOnline, isFalse);
      expect(result.message, contains('Invalid'));
    });
  });
}
