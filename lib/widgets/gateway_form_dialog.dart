import 'package:flutter/material.dart';

import '../models/gateway_config.dart';
import '../services/api_client.dart';

class GatewayFormDialog extends StatefulWidget {
  final GatewayConfig? initialGateway;
  final ApiClient apiClient;

  const GatewayFormDialog({
    super.key,
    this.initialGateway,
    required this.apiClient,
  });

  @override
  State<GatewayFormDialog> createState() => _GatewayFormDialogState();
}

class _GatewayFormDialogState extends State<GatewayFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _ipController;
  late final TextEditingController _portController;

  bool _isTesting = false;
  GatewayStatusResult? _statusResult;

  bool get _isEditing => widget.initialGateway != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialGateway;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _ipController = TextEditingController(text: initial?.ip ?? '');
    _portController = TextEditingController(
      text: (initial?.port ?? GatewayConfig.defaultPort).toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  GatewayConfig _buildCandidateConfig({required String id}) {
    return GatewayConfig(
      id: id,
      name: _nameController.text.trim(),
      ip: _ipController.text.trim(),
      port: int.parse(_portController.text.trim()),
    );
  }

  Future<void> _testConnection() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isTesting = true;
      _statusResult = null;
    });

    final candidate = _buildCandidateConfig(
      id: widget.initialGateway?.id ?? 'test',
    );
    final result = await widget.apiClient.checkStatus(candidate);
    if (!mounted) {
      return;
    }

    setState(() {
      _isTesting = false;
      _statusResult = result;
    });
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final id = widget.initialGateway?.id ??
        DateTime.now().microsecondsSinceEpoch.toString();
    Navigator.of(context).pop(_buildCandidateConfig(id: id));
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter a gateway name.';
    }
    return null;
  }

  String? _validateIp(String? value) {
    if (value == null || !GatewayConfig.isValidIp(value.trim())) {
      return 'Enter a valid IPv4 address.';
    }
    return null;
  }

  String? _validatePort(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || !GatewayConfig.isValidPort(parsed)) {
      return 'Enter a port between 1 and 65535.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? 'Edit Gateway' : 'Add Gateway'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. Home Gateway',
                ),
                textInputAction: TextInputAction.next,
                validator: _validateName,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ipController,
                decoration: const InputDecoration(
                  labelText: 'IP Address',
                  hintText: 'e.g. 192.168.1.50',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                validator: _validateIp,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _portController,
                decoration: const InputDecoration(
                  labelText: 'Port',
                  hintText: '80',
                ),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                validator: _validatePort,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _isTesting ? null : _testConnection,
                icon: _isTesting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_find),
                label: Text(_isTesting ? 'Testing...' : 'Test Connection'),
              ),
              if (_statusResult != null) ...<Widget>[
                const SizedBox(height: 12),
                _StatusFeedback(result: _statusResult!),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _StatusFeedback extends StatelessWidget {
  final GatewayStatusResult result;

  const _StatusFeedback({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = result.isOnline
        ? (isDark ? Colors.green.shade300 : Colors.green.shade700)
        : theme.colorScheme.error;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(
          result.isOnline ? Icons.check_circle : Icons.error_outline,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            result.message,
            style: TextStyle(color: color),
          ),
        ),
      ],
    );
  }
}
