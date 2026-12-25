import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/background_sync_service.dart';
import '../services/backup_service.dart';
import '../services/battery_settings_service.dart';
import '../services/history_service.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  final StorageService storageService;
  final HistoryService? historyService;
  final ThemeMode themeMode;
  final bool autoRefreshEnabled;
  final bool keepScreenAwake;
  final int refreshIntervalSeconds;
  final Locale? locale;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<bool> onAutoRefreshChanged;
  final ValueChanged<bool>? onKeepScreenAwakeChanged;
  final ValueChanged<int> onRefreshIntervalChanged;
  final ValueChanged<Locale?> onLocaleChanged;
  final VoidCallback? onBackupRestored;

  const SettingsScreen({
    super.key,
    required this.storageService,
    this.historyService,
    required this.themeMode,
    this.autoRefreshEnabled = true,
    this.keepScreenAwake = false,
    required this.refreshIntervalSeconds,
    this.locale,
    required this.onThemeModeChanged,
    required this.onAutoRefreshChanged,
    this.onKeepScreenAwakeChanged,
    required this.onRefreshIntervalChanged,
    required this.onLocaleChanged,
    this.onBackupRestored,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  static const String _systemLocaleValue = 'system';

  late bool _backgroundSyncEnabled;
  late int _retentionDays;
  BackgroundSyncStatus? _lastSyncStatus;
  int _dbSizeBytes = 0;
  int _readingCount = 0;
  bool _loadedHistoryStats = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _backgroundSyncEnabled = widget.storageService.isBackgroundSyncEnabled();
    _retentionDays = widget.storageService.loadRetentionDays();
    _lastSyncStatus = widget.storageService.loadBackgroundSyncStatus();
    _loadHistoryStats();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reloadSyncStatus();
    }
  }

  Future<void> _reloadSyncStatus() async {
    await widget.storageService.reload();
    if (!mounted) {
      return;
    }
    setState(() {
      _lastSyncStatus = widget.storageService.loadBackgroundSyncStatus();
    });
    await _loadHistoryStats();
  }

  Future<void> _loadHistoryStats() async {
    final historyService = widget.historyService;
    if (historyService == null) {
      return;
    }
    try {
      final sizeBytes = await historyService.getDatabaseSizeBytes();
      final count = await historyService.countReadings();
      if (!mounted) {
        return;
      }
      setState(() {
        _dbSizeBytes = sizeBytes;
        _readingCount = count;
        _loadedHistoryStats = true;
      });
    } on Exception {
      // Ignore stats error on Settings screen.
    }
  }

  String _retentionLabel(AppLocalizations l10n, int days) {
    if (days <= 0) {
      return l10n.retentionUnlimited;
    }
    return l10n.retentionDaysOption(days);
  }

  Future<void> _showRetentionSheet() async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final primary = Theme.of(sheetContext).colorScheme.primary;
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  l10n.retentionPolicyLabel,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              for (final days in StorageService.supportedRetentionDays)
                ListTile(
                  title: Text(_retentionLabel(l10n, days)),
                  trailing: days == _retentionDays
                      ? Icon(Icons.check, color: primary)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(days),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (chosen == null) {
      return;
    }
    setState(() {
      _retentionDays = chosen;
    });
    await widget.storageService.saveRetentionDays(chosen);
  }

  Future<void> _showClearHistoryDialog() async {
    final historyService = widget.historyService;
    if (historyService == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final aliases = widget.storageService.loadNodeAliases();
    final nodeIds = await historyService.listNodeIds();
    if (!mounted) {
      return;
    }

    const allNodesToken = '__ALL__';
    final selectedTarget = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.clearHistoryTitle),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(allNodesToken),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.delete_sweep_outlined,
                  color: Theme.of(dialogContext).colorScheme.error,
                ),
                const SizedBox(width: 12),
                Text(l10n.clearAllNodes),
              ],
            ),
          ),
          for (final nodeId in nodeIds)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(nodeId),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.sensors),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      aliases[nodeId]?.trim().isNotEmpty == true
                          ? '${aliases[nodeId]} ($nodeId)'
                          : nodeId,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (selectedTarget == null || !mounted) {
      return;
    }

    final isAll = selectedTarget == allNodesToken;
    final displayName = aliases[selectedTarget]?.trim().isNotEmpty == true
        ? aliases[selectedTarget]!
        : selectedTarget;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (confirmContext) => AlertDialog(
        title: Text(l10n.clearHistoryTitle),
        content: Text(
          isAll
              ? l10n.clearAllHistoryConfirm
              : l10n.clearNodeHistoryConfirm(displayName),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(confirmContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(confirmContext).colorScheme.error,
              foregroundColor: Theme.of(confirmContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(confirmContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    final deleted = isAll
        ? await historyService.clearAllHistory()
        : await historyService.clearNodeHistory(selectedTarget);
    if (!mounted) {
      return;
    }
    await _loadHistoryStats();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.historyCleared(deleted))),
      );
  }

  Future<void> _exportBackup() async {
    final l10n = AppLocalizations.of(context);
    try {
      await exportBackupFile(widget.storageService);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.backupExportError(error.toString()))),
        );
    }
  }

  Future<void> _importBackup() async {
    final l10n = AppLocalizations.of(context);
    final BackupData? backup;
    try {
      backup = await pickAndParseBackupFile();
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.backupImportError(error.toString()))),
        );
      return;
    }

    if (backup == null || !mounted) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (confirmContext) => AlertDialog(
        title: Text(l10n.importBackupTitle),
        content: Text(
          l10n.importBackupConfirm(
            backup!.gateways.length,
            backup.alertRules.length,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(confirmContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(confirmContext).pop(true),
            child: Text(l10n.restore),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    await applyBackupData(widget.storageService, backup);
    if (!mounted) {
      return;
    }
    setState(() {
      _retentionDays = backup!.retentionDays;
    });
    widget.onBackupRestored?.call();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.backupRestored)),
      );
  }

  Future<void> _toggleBackgroundSync(bool enabled) async {
    setState(() {
      _backgroundSyncEnabled = enabled;
    });
    await widget.storageService.setBackgroundSyncEnabled(enabled);
    try {
      if (enabled) {
        await BackgroundSyncService.initializeAndSchedule(
          replaceExisting: true,
        );
      } else {
        await BackgroundSyncService.cancel();
      }
    } on Exception {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.backgroundSyncError)),
      );
    }
  }

  Future<void> _openBatterySettings() async {
    final opened =
        await BatterySettingsService.openBatteryOptimizationSettings();
    if (!opened && mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.openBatterySettingsError)),
        );
    }
  }

  String _languageOptionLabel(AppLocalizations l10n, String code) {
    switch (code) {
      case 'en':
        return '🇬🇧 ${l10n.languageEnglish}';
      case 'pl':
        return '🇵🇱 ${l10n.languagePolish}';
      default:
        return '🌐 ${l10n.languageSystem}';
    }
  }

  Future<void> _showLanguageSheet(String selectedLocale) async {
    final l10n = AppLocalizations.of(context);
    const optionCodes = <String>[_systemLocaleValue, 'en', 'pl'];

    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final primary = Theme.of(sheetContext).colorScheme.primary;
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  l10n.languageSection,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              for (final code in optionCodes)
                ListTile(
                  title: Text(_languageOptionLabel(l10n, code)),
                  trailing: code == selectedLocale
                      ? Icon(Icons.check, color: primary)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(code),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (chosen == null) {
      return;
    }
    widget.onLocaleChanged(
      chosen == _systemLocaleValue ? null : Locale(chosen),
    );
  }

  String _formatSyncStatusText(AppLocalizations l10n) {
    final status = _lastSyncStatus;
    if (status == null) {
      return l10n.lastBackgroundSyncNever;
    }
    final localTime = DateTime.fromMillisecondsSinceEpoch(
      status.timestampMs,
      isUtc: true,
    ).toLocal();
    final formattedTime = _formatDateTime(localTime);
    if (status.isSuccess) {
      return l10n.lastBackgroundSyncOk(formattedTime, status.savedCount);
    }
    return l10n.lastBackgroundSyncFailed(
      formattedTime,
      status.errorMessage ?? l10n.unableToReachGateway,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final mutedColor = theme.colorScheme.onSurfaceVariant;
    final selectedLocale = widget.locale?.languageCode ?? _systemLocaleValue;
    final statusFailed = _lastSyncStatus != null && !_lastSyncStatus!.isSuccess;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              l10n.appearanceSection,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                  EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              segments: <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  label: Text(
                    l10n.themeSystem,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  label: Text(
                    l10n.themeLight,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  label: Text(
                    l10n.themeDark,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: <ThemeMode>{widget.themeMode},
              onSelectionChanged: (selection) {
                widget.onThemeModeChanged(selection.first);
              },
            ),
            const SizedBox(height: 24),
            Text(
              l10n.languageSection,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _showLanguageSheet(selectedLocale),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _languageOptionLabel(l10n, selectedLocale),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyLarge,
                      ),
                    ),
                    Icon(Icons.arrow_drop_down, color: mutedColor),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              l10n.refreshAndSyncSection,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.autoRefreshTitle),
              subtitle: Text(l10n.autoRefreshSubtitle),
              value: widget.autoRefreshEnabled,
              onChanged: widget.onAutoRefreshChanged,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.keepScreenAwakeTitle),
              subtitle: Text(l10n.keepScreenAwakeSubtitle),
              value: widget.keepScreenAwake,
              onChanged: widget.onKeepScreenAwakeChanged,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.refreshIntervalDescription,
              style: textTheme.bodySmall?.copyWith(color: mutedColor),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: StorageService.supportedRefreshIntervalsSeconds
                  .map(
                    (seconds) => ButtonSegment<int>(
                      value: seconds,
                      label: Text(
                        l10n.secondsLabel(seconds),
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  )
                  .toList(),
              selected: <int>{widget.refreshIntervalSeconds},
              onSelectionChanged: widget.autoRefreshEnabled
                  ? (selection) {
                      widget.onRefreshIntervalChanged(selection.first);
                    }
                  : null,
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.backgroundSyncTitle),
              subtitle: Text(l10n.backgroundSyncSubtitle),
              value: _backgroundSyncEnabled,
              onChanged: _toggleBackgroundSync,
            ),
            Text(
              _formatSyncStatusText(l10n),
              style: textTheme.bodySmall?.copyWith(
                color: statusFailed ? theme.colorScheme.error : mutedColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.batteryOptimizationNote,
              style: textTheme.bodySmall?.copyWith(color: mutedColor),
            ),
            if (theme.platform == TargetPlatform.android)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: 4,
                    ),
                  ),
                  onPressed: _openBatterySettings,
                  icon: const Icon(Icons.battery_saver_outlined, size: 18),
                  label: Text(l10n.openBatterySettings),
                ),
              ),
            const SizedBox(height: 24),
            Text(
              l10n.dataAndStorageSection,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.historyService == null
                  ? l10n.historyStorageUnavailable
                  : _loadedHistoryStats
                      ? l10n.historyDatabaseStats(
                          _formatBytes(_dbSizeBytes),
                          _readingCount,
                        )
                      : '...',
              style: textTheme.bodySmall?.copyWith(color: mutedColor),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.retentionPolicyLabel,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _showRetentionSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _retentionLabel(l10n, _retentionDays),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyLarge,
                      ),
                    ),
                    Icon(Icons.arrow_drop_down, color: mutedColor),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              onPressed: widget.historyService == null
                  ? null
                  : _showClearHistoryDialog,
              icon: const Icon(Icons.delete_outline),
              label: Text(l10n.clearHistory),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _exportBackup,
                    icon: const Icon(Icons.upload_file),
                    label: Text(
                      l10n.exportBackup,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _importBackup,
                    icon: const Icon(Icons.download),
                    label: Text(
                      l10n.importBackup,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024 * 1024) {
    final kb = bytes / 1024;
    return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} KB';
  }
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1)} MB';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _formatDateTime(DateTime dt) {
  return '${dt.year}-${_twoDigits(dt.month)}-${_twoDigits(dt.day)} '
      '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';
}
