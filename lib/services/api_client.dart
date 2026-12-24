import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/gateway_config.dart';
import '../models/node.dart';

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

class GatewayNodesResult {
  final GatewayConfig gateway;
  final Map<String, Node> nodes;
  final String? errorMessage;

  const GatewayNodesResult({
    required this.gateway,
    required this.nodes,
    this.errorMessage,
  });

  bool get isSuccess => errorMessage == null;
}

class NodeResult {
  final GatewayConfig gateway;
  final Node? node;
  final String? errorMessage;

  const NodeResult({
    required this.gateway,
    this.node,
    this.errorMessage,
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
      );
    } on TimeoutException {
      return GatewayStatusResult(
        isOnline: false,
        message: 'Connection timed out after ${_formatTimeoutLabel()}.',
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

  Future<GatewayNodesResult> fetchNodes(GatewayConfig gateway) async {
    if (!gateway.isValid) {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Invalid gateway IP address or port.',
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
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return GatewayNodesResult(
          gateway: gateway,
          nodes: const <String, Node>{},
          errorMessage: 'Invalid response format from gateway.',
        );
      }

      final nodes = Node.parseNodesResponse(decoded);
      return GatewayNodesResult(gateway: gateway, nodes: nodes);
    } on TimeoutException {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Connection timed out after ${_formatTimeoutLabel()}.',
      );
    } on SocketException {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage:
            'Could not reach gateway at ${gateway.ip}:${gateway.port}.',
      );
    } on http.ClientException catch (error) {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Network error: ${error.message}',
      );
    } on FormatException catch (error) {
      return GatewayNodesResult(
        gateway: gateway,
        nodes: const <String, Node>{},
        errorMessage: 'Invalid response format: ${error.message}',
      );
    }
  }

  Future<NodeResult> fetchNode(GatewayConfig gateway, String nodeId) async {
    if (!gateway.isValid) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Invalid gateway IP address or port.',
      );
    }
    if (nodeId.trim().isEmpty) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Node ID cannot be empty.',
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
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return NodeResult(
          gateway: gateway,
          errorMessage: 'Invalid response format from gateway.',
        );
      }

      return NodeResult(gateway: gateway, node: Node.fromJson(decoded));
    } on TimeoutException {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Connection timed out after ${_formatTimeoutLabel()}.',
      );
    } on SocketException {
      return NodeResult(
        gateway: gateway,
        errorMessage:
            'Could not reach gateway at ${gateway.ip}:${gateway.port}.',
      );
    } on http.ClientException catch (error) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Network error: ${error.message}',
      );
    } on FormatException catch (error) {
      return NodeResult(
        gateway: gateway,
        errorMessage: 'Invalid response format: ${error.message}',
      );
    }
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
