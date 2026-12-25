import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/background_sync_service.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  final StorageService storageService;
  final ThemeMode themeMode;
  final bool autoRefreshEnabled;
  final int refreshIntervalSeconds;
  final Locale? locale;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<bool> onAutoRefreshChanged;
  final ValueChanged<int> onRefreshIntervalChanged;
  final ValueChanged<Locale?> onLocaleChanged;

  const SettingsScreen({
    super.key,
    required this.storageService,
    required this.themeMode,
    this.autoRefreshEnabled = true,
    required this.refreshIntervalSeconds,
    this.locale,
    required this.onThemeModeChanged,
    required this.onAutoRefreshChanged,
    required this.onRefreshIntervalChanged,
    required this.onLocaleChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  static const String _systemLocaleValue = 'system';

  late bool _backgroundSyncEnabled;
  BackgroundSyncStatus? _lastSyncStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _backgroundSyncEnabled = widget.storageService.isBackgroundSyncEnabled();
    _lastSyncStatus = widget.storageService.loadBackgroundSyncStatus();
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
            DropdownButtonFormField<String>(
              key: ValueKey<String>(selectedLocale),
              initialValue: selectedLocale,
              isExpanded: true,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
              items: <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(
                  value: _systemLocaleValue,
                  child: Text(
                    '🌐 ${l10n.languageSystem}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DropdownMenuItem<String>(
                  value: 'en',
                  child: Text(
                    '🇬🇧 ${l10n.languageEnglish}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DropdownMenuItem<String>(
                  value: 'pl',
                  child: Text(
                    '🇵🇱 ${l10n.languagePolish}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              onChanged: (code) {
                if (code == null) {
                  return;
                }
                widget.onLocaleChanged(
                  code == _systemLocaleValue ? null : Locale(code),
                );
              },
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
          ],
        ),
      ),
    );
  }
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _formatDateTime(DateTime dt) {
  return '${dt.year}-${_twoDigits(dt.month)}-${_twoDigits(dt.day)} '
      '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';
}
