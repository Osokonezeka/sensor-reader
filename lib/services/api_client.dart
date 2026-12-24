import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/gateway_config.dart';

class GatewayStatusResult {
  final bool isOnline;
  final int? statusCode;
  final String message;

  const GatewayStatusResult({
    required this.isOnline,
    this.statusCode,
    required this.message,
  });
}

class ApiClient {
  static const Duration defaultTimeout = Duration(seconds: 4);
  static const String statusEndpoint = '/api/status';

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  ApiClient({
    http.Client? client,
    this.timeout = defaultTimeout,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  Future<GatewayStatusResult> checkStatus(GatewayConfig gateway) async {
    if (!gateway.isValid) {
      return const GatewayStatusResult(
        isOnline: false,
        message: 'Invalid gateway IP address or port.',
      );
    }

    final uri = Uri(
      scheme: 'http',
      host: gateway.ip,
      port: gateway.port,
      path: statusEndpoint,
    );

    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode == HttpStatus.ok) {
        return GatewayStatusResult(
          isOnline: true,
          statusCode: response.statusCode,
          message: 'Gateway reachable.',
        );
      }
      return GatewayStatusResult(
        isOnline: false,
        statusCode: response.statusCode,
        message: 'Gateway returned HTTP ${response.statusCode}.',
      );
    } on TimeoutException {
      final durationLabel = timeout.inSeconds >= 1
          ? '${timeout.inSeconds} seconds'
          : '${timeout.inMilliseconds} ms';
      return GatewayStatusResult(
        isOnline: false,
        message: 'Connection timed out after $durationLabel.',
      );
    } on SocketException {
      return GatewayStatusResult(
        isOnline: false,
        message: 'Could not reach gateway at ${gateway.ip}:${gateway.port}.',
      );
    } on http.ClientException catch (error) {
      return GatewayStatusResult(
        isOnline: false,
        message: 'Network error: ${error.message}',
      );
    } on FormatException {
      return const GatewayStatusResult(
        isOnline: false,
        message: 'Invalid gateway address or response format.',
      );
    }
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
