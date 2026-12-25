import 'package:flutter/material.dart';

import '../l10n/api_error_localizer.dart';
import '../l10n/app_localizations.dart';
import '../models/gateway_config.dart';
import '../services/api_client.dart';

class GatewayFormDialog extends StatefulWidget {
  final GatewayConfig? initialGateway;
  final String? initialIp;
  final int? initialPort;
  final ApiClient apiClient;

  const GatewayFormDialog({
    super.key,
    this.initialGateway,
    this.initialIp,
    this.initialPort,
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
    _ipController = TextEditingController(
      text: initial?.ip ?? widget.initialIp ?? '',
    );
    _portController = TextEditingController(
      text: (initial?.port ?? widget.initialPort ?? GatewayConfig.defaultPort)
          .toString(),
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

  String? _validateName(AppLocalizations l10n, String? value) {
    if (value == null || value.trim().isEmpty) {
      return l10n.nameValidationError;
    }
    return null;
  }

  String? _validateIp(AppLocalizations l10n, String? value) {
    if (value == null || !GatewayConfig.isValidIp(value.trim())) {
      return l10n.ipValidationError;
    }
    return null;
  }

  String? _validatePort(AppLocalizations l10n, String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || !GatewayConfig.isValidPort(parsed)) {
      return l10n.portValidationError;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(_isEditing ? l10n.editGatewayTitle : l10n.addGatewayTitle),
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
                decoration: InputDecoration(
                  labelText: l10n.nameLabel,
                  hintText: l10n.nameHint,
                ),
                textInputAction: TextInputAction.next,
                validator: (value) => _validateName(l10n, value),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ipController,
                decoration: InputDecoration(
                  labelText: l10n.ipLabel,
                  hintText: l10n.ipHint,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                validator: (value) => _validateIp(l10n, value),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _portController,
                decoration: InputDecoration(
                  labelText: l10n.portLabel,
                  hintText: '80',
                ),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                validator: (value) => _validatePort(l10n, value),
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
                label: Text(
                  _isTesting ? l10n.testingConnection : l10n.testConnection,
                ),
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
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(l10n.save),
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
    final l10n = AppLocalizations.of(context);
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
            localizeStatusResult(l10n, result),
            style: TextStyle(color: color),
          ),
        ),
      ],
    );
  }
}
