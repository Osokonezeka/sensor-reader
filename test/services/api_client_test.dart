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

  group('ApiClient.fetchNodes', () {
    test('parses nodes from GET /api/nodes on HTTP 200', () async {
      Uri? requestedUri;
      const body = '''
{
  "nodes": {
    "G0zwXV": {
      "sensors": {
        "jv11hk": [
          {"unit": "", "type": 106, "raw": 6125, "value": 61.25}
        ]
      },
      "age_s": 1,
      "seq": 0,
      "rssi_dbm": -79,
      "updated_at": 4616,
      "vbat_v": 4,
      "snr_db": 12,
      "node_id": "G0zwXV"
    }
  }
}
''';
      final client = ApiClient(
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response(body, 200);
        }),
      );

      final result = await client.fetchNodes(gateway);

      expect(requestedUri.toString(), 'http://192.168.1.50:8080/api/nodes');
      expect(result.isSuccess, isTrue);
      expect(result.nodes, hasLength(1));

      final node = result.nodes['G0zwXV']!;
      expect(node.nodeId, 'G0zwXV');
      expect(node.sensors['jv11hk']!.first.displayName, 'DS18B20');
      expect(node.sensors['jv11hk']!.first.displayUnit, '°C');
      expect(node.sensors['jv11hk']!.first.value, 61.25);
    });

    test('returns empty map when gateway returns no nodes', () async {
      final client = ApiClient(
        client: MockClient((_) async => http.Response('{"nodes":{}}', 200)),
      );

      final result = await client.fetchNodes(gateway);

      expect(result.isSuccess, isTrue);
      expect(result.nodes, isEmpty);
    });

    test('returns error when request times out', () async {
      final client = ApiClient(
        timeout: const Duration(milliseconds: 50),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{"nodes":{}}', 200);
        }),
      );

      final result = await client.fetchNodes(gateway);

      expect(result.isSuccess, isFalse);
      expect(result.nodes, isEmpty);
      expect(result.errorMessage!.toLowerCase(), contains('timed out'));
    });

    test('returns error on non-200 HTTP response', () async {
      final client = ApiClient(
        client: MockClient((_) async => http.Response('error', 503)),
      );

      final result = await client.fetchNodes(gateway);

      expect(result.isSuccess, isFalse);
      expect(result.nodes, isEmpty);
      expect(result.errorMessage, contains('503'));
    });

    test('returns error on malformed JSON payloads', () async {
      for (final payload in <String>['{bad json', '[]', '{}']) {
        final client = ApiClient(
          client: MockClient((_) async => http.Response(payload, 200)),
        );

        final result = await client.fetchNodes(gateway);

        expect(result.isSuccess, isFalse, reason: payload);
        expect(result.nodes, isEmpty, reason: payload);
        expect(
          result.errorMessage!.toLowerCase(),
          contains('invalid'),
          reason: payload,
        );
      }
    });

    test('returns error on SocketException', () async {
      final client = ApiClient(
        client: MockClient((_) async {
          throw const SocketException('Connection refused');
        }),
      );

      final result = await client.fetchNodes(gateway);

      expect(result.isSuccess, isFalse);
      expect(result.errorMessage, contains('192.168.1.50:8080'));
    });

    test('rejects invalid gateway config without sending a request', () async {
      var called = false;
      final client = ApiClient(
        client: MockClient((_) async {
          called = true;
          return http.Response('{"nodes":{}}', 200);
        }),
      );
      const invalidGateway = GatewayConfig(
        id: 'gw-bad',
        name: 'Bad',
        ip: '999.0.0.1',
      );

      final result = await client.fetchNodes(invalidGateway);

      expect(called, isFalse);
      expect(result.isSuccess, isFalse);
      expect(result.errorMessage, contains('Invalid'));
    });
  });

  group('ApiClient.fetchNode', () {
    test('parses single node from GET /api/nodes/<id> on HTTP 200', () async {
      Uri? requestedUri;
      const body = '''
{
  "sensors": {
    "jv11hk": [
      {"unit": "", "type": 106, "raw": 6125, "value": 61.25}
    ]
  },
  "age_s": 2,
  "seq": 5,
  "rssi_dbm": -72,
  "updated_at": 9001,
  "vbat_v": 4.1,
  "snr_db": 15,
  "node_id": "G0zwXV"
}
''';
      final client = ApiClient(
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response(body, 200);
        }),
      );

      final result = await client.fetchNode(gateway, 'G0zwXV');

      expect(
        requestedUri.toString(),
        'http://192.168.1.50:8080/api/nodes/G0zwXV',
      );
      expect(result.isSuccess, isTrue);
      final node = result.node!;
      expect(node.nodeId, 'G0zwXV');
      expect(node.seq, 5);
      expect(node.rssiDbm, -72);
      expect(node.updatedAt, 9001);
      expect(node.sensors['jv11hk']!.first.displayName, 'DS18B20');
      expect(node.sensors['jv11hk']!.first.displayUnit, '°C');
    });

    test('encodes special characters in nodeId path segment', () async {
      Uri? requestedUri;
      final client = ApiClient(
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response('not found', 404);
        }),
      );

      await client.fetchNode(gateway, 'node/1');

      expect(
        requestedUri.toString(),
        'http://192.168.1.50:8080/api/nodes/node%2F1',
      );
    });

    test('returns error on HTTP 404', () async {
      final client = ApiClient(
        client: MockClient((_) async => http.Response('missing', 404)),
      );

      final result = await client.fetchNode(gateway, 'G0zwXV');

      expect(result.isSuccess, isFalse);
      expect(result.node, isNull);
      expect(result.errorMessage, contains('404'));
    });

    test('returns error when request times out', () async {
      final client = ApiClient(
        timeout: const Duration(milliseconds: 50),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{}', 200);
        }),
      );

      final result = await client.fetchNode(gateway, 'G0zwXV');

      expect(result.isSuccess, isFalse);
      expect(result.errorMessage!.toLowerCase(), contains('timed out'));
    });

    test('returns error on malformed JSON payloads', () async {
      for (final payload in <String>['{bad', '[]', '{"node_id":123}']) {
        final client = ApiClient(
          client: MockClient((_) async => http.Response(payload, 200)),
        );

        final result = await client.fetchNode(gateway, 'G0zwXV');

        expect(result.isSuccess, isFalse, reason: payload);
        expect(result.node, isNull, reason: payload);
        expect(
          result.errorMessage!.toLowerCase(),
          contains('invalid'),
          reason: payload,
        );
      }
    });

    test('returns error on SocketException', () async {
      final client = ApiClient(
        client: MockClient((_) async {
          throw const SocketException('Connection refused');
        }),
      );

      final result = await client.fetchNode(gateway, 'G0zwXV');

      expect(result.isSuccess, isFalse);
      expect(result.errorMessage, contains('192.168.1.50:8080'));
    });

    test('rejects invalid gateway or empty nodeId without request', () async {
      var called = false;
      final client = ApiClient(
        client: MockClient((_) async {
          called = true;
          return http.Response('{}', 200);
        }),
      );
      const invalidGateway = GatewayConfig(
        id: 'gw-bad',
        name: 'Bad',
        ip: '999.0.0.1',
      );

      final badGateway = await client.fetchNode(invalidGateway, 'G0zwXV');
      final emptyId = await client.fetchNode(gateway, '   ');

      expect(called, isFalse);
      expect(badGateway.isSuccess, isFalse);
      expect(emptyId.isSuccess, isFalse);
    });
  });
}
