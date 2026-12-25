import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/gateway_config.dart';
import '../models/node.dart';

enum ApiErrorCode {
  invalidConfig,
  emptyNodeId,
  httpError,
  timeout,
  unreachable,
  networkError,
  invalidFormat,
}

class GatewayStatusResult {
  final bool isOnline;
  final int? statusCode;
  final String message;
  final ApiErrorCode? errorCode;
  final String? errorDetail;

  const GatewayStatusResult({
    required this.isOnline,
    this.statusCode,
    required this.message,
    this.errorCode,
    this.errorDetail,
  });
}

class GatewayNodesResult {
  final GatewayConfig gateway;
  final Map<String, Node> nodes;
  final String? errorMessage;
  final ApiErrorCode? errorCode;
  final String? errorDetail;
  final int? statusCode;

  const GatewayNodesResult({
    required this.gateway,
    required this.nodes,
    this.errorMessage,
    this.errorCode,
    this.errorDetail,
    this.statusCode,
  });

  bool get isSuccess => errorMessage == null;
}

class NodeResult {
  final GatewayConfig gateway;
  final Node? node;
  final String? errorMessage;
  final ApiErrorCode? errorCode;
  final String? errorDetail;
  final int? statusCode;

  const NodeResult({
    required this.gateway,
    this.node,
    this.errorMessage,
    this.errorCode,
    this.errorDetail,
    this.statusCode,
  });

  bool get isSuccess => node != null && errorMessage == null;
}

class ApiClient {
  static const Duration defaultTimeout = Duration(seconds: 4);
  static const String statusEndpoint = '/api/status';
  static const String nodesEndpoint = '/api/nodes';

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  ApiClient({
    http.Client? client,
    this.timeout = defaultTimeout,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  Uri _buildUri(GatewayConfig gateway, String path) {
    return Uri(
      scheme: 'http',
      host: gateway.ip,
      port: gateway.port,
      path: path,
    );
  }

  String _formatTimeoutLabel() {
    return timeout.inSeconds >= 1
        ? '${timeout.inSeconds} seconds'
        : '${timeout.inMilliseconds} ms';
  }

  Future<GatewayStatusResult> checkStatus(GatewayConfig gateway) async {
    if (!gateway.isValid) {
      return const GatewayStatusResult(
        isOnline: false,
        message: 'Invalid gateway IP address or port.',
        errorCode: ApiErrorCode.invalidConfig,
      );
    }

    final uri = _buildUri(gateway, statusEndpoint);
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
        errorCode: ApiErrorCode.httpError,
      );
    } on TimeoutException {
      final label = _formatTimeoutLabel();
      return GatewayStatusResult(
        isOnline: false,
        message: 'Connection timed out after $label.',
        errorCode: ApiErrorCode.timeout,
        errorDetail: label,
      );
    } on SocketException {
      final address = '${gateway.ip}:${gateway.port}';
      return GatewayStatusResult(
        isOnline: false,
        message: 'Could not reach gateway at $address.',
        errorCode: ApiErrorCode.unreachable,
        errorDetail: address,
      );
    } on http.ClientException catch (error) {
      return GatewayStatusResult(
        isOnline: false,
        message: 'Network error: ${error.message}',
        errorCode: ApiErrorCode.networkError,
        errorDetail: error.message,
      );
    } on FormatException catch (error) {
      return GatewayStatusResult(
        isOnline: false,
        message: 'Invalid gateway address or response format.',
        errorCode: ApiErrorCode.invalidFormat,
        errorDetail: error.message,
      );
    }
  }

  Future<GatewayNodesResult> fetchNodes(GatewayConfig gateway) async {
    if (!gateway.isValid) {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Invalid gateway IP address or port.',
        errorCode: ApiErrorCode.invalidConfig,
      );
    }

    final uri = _buildUri(gateway, nodesEndpoint);
    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        return GatewayNodesResult(
          gateway: gateway,
          nodes: const <String, Node>{},
          errorMessage: 'Gateway returned HTTP ${response.statusCode}.',
          errorCode: ApiErrorCode.httpError,
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return GatewayNodesResult(
          gateway: gateway,
          nodes: const <String, Node>{},
          errorMessage: 'Invalid response format from gateway.',
          errorCode: ApiErrorCode.invalidFormat,
          errorDetail: 'expected JSON object',
        );
      }

      final nodes = Node.parseNodesResponse(decoded);
      return GatewayNodesResult(gateway: gateway, nodes: nodes);
    } on TimeoutException {
      final label = _formatTimeoutLabel();
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Connection timed out after $label.',
        errorCode: ApiErrorCode.timeout,
        errorDetail: label,
      );
    } on SocketException {
      final address = '${gateway.ip}:${gateway.port}';
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Could not reach gateway at $address.',
        errorCode: ApiErrorCode.unreachable,
        errorDetail: address,
      );
    } on http.ClientException catch (error) {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Network error: ${error.message}',
        errorCode: ApiErrorCode.networkError,
        errorDetail: error.message,
      );
    } on FormatException catch (error) {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Invalid response format: ${error.message}',
        errorCode: ApiErrorCode.invalidFormat,
        errorDetail: error.message,
      );
    }
  }

  Future<NodeResult> fetchNode(GatewayConfig gateway, String nodeId) async {
    if (!gateway.isValid) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Invalid gateway IP address or port.',
        errorCode: ApiErrorCode.invalidConfig,
      );
    }
    if (nodeId.trim().isEmpty) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Node ID cannot be empty.',
        errorCode: ApiErrorCode.emptyNodeId,
      );
    }

    final uri = Uri(
      scheme: 'http',
      host: gateway.ip,
      port: gateway.port,
      pathSegments: <String>['api', 'nodes', nodeId],
    );

    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        return NodeResult(
          gateway: gateway,
          errorMessage: 'Gateway returned HTTP ${response.statusCode}.',
          errorCode: ApiErrorCode.httpError,
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return NodeResult(
          gateway: gateway,
          errorMessage: 'Invalid response format from gateway.',
          errorCode: ApiErrorCode.invalidFormat,
          errorDetail: 'expected JSON object',
        );
      }

      return NodeResult(gateway: gateway, node: Node.fromJson(decoded));
    } on TimeoutException {
      final label = _formatTimeoutLabel();
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Connection timed out after $label.',
        errorCode: ApiErrorCode.timeout,
        errorDetail: label,
      );
    } on SocketException {
      final address = '${gateway.ip}:${gateway.port}';
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Could not reach gateway at $address.',
        errorCode: ApiErrorCode.unreachable,
        errorDetail: address,
      );
    } on http.ClientException catch (error) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Network error: ${error.message}',
        errorCode: ApiErrorCode.networkError,
        errorDetail: error.message,
      );
    } on FormatException catch (error) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Invalid response format: ${error.message}',
        errorCode: ApiErrorCode.invalidFormat,
        errorDetail: error.message,
      );
    }
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
