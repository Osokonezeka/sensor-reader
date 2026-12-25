import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/background_sync_service.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  final StorageService storageService;
  final ThemeMode themeMode;
  final int refreshIntervalSeconds;
  final Locale? locale;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<int> onRefreshIntervalChanged;
  final ValueChanged<Locale?> onLocaleChanged;

  const SettingsScreen({
    super.key,
    required this.storageService,
    required this.themeMode,
    required this.refreshIntervalSeconds,
    this.locale,
    required this.onThemeModeChanged,
    required this.onRefreshIntervalChanged,
    required this.onLocaleChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String _systemLocaleValue = 'system';

  late bool _backgroundSyncEnabled;

  @override
  void initState() {
    super.initState();
    _backgroundSyncEnabled = widget.storageService.isBackgroundSyncEnabled();
  }

  Future<void> _toggleBackgroundSync(bool enabled) async {
    setState(() {
      _backgroundSyncEnabled = enabled;
    });
    await widget.storageService.setBackgroundSyncEnabled(enabled);
    try {
      if (enabled) {
        await BackgroundSyncService.initializeAndSchedule();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final mutedColor = Theme.of(context).colorScheme.onSurfaceVariant;
    final selectedLocale = widget.locale?.languageCode ?? _systemLocaleValue;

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
              segments: <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: const Icon(Icons.brightness_auto),
                  label: Text(l10n.themeSystem),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: const Icon(Icons.light_mode),
                  label: Text(l10n.themeLight),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: const Icon(Icons.dark_mode),
                  label: Text(l10n.themeDark),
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
            SegmentedButton<String>(
              segments: <ButtonSegment<String>>[
                ButtonSegment<String>(
                  value: _systemLocaleValue,
                  label: Text(l10n.languageSystem),
                ),
                ButtonSegment<String>(
                  value: 'en',
                  label: Text(l10n.languageEnglish),
                ),
                ButtonSegment<String>(
                  value: 'pl',
                  label: Text(l10n.languagePolish),
                ),
              ],
              selected: <String>{selectedLocale},
              onSelectionChanged: (selection) {
                final code = selection.first;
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
            const SizedBox(height: 4),
            Text(
              l10n.refreshIntervalDescription,
              style: textTheme.bodySmall?.copyWith(color: mutedColor),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: StorageService.supportedRefreshIntervalsSeconds
                  .map(
                    (seconds) => ButtonSegment<int>(
                      value: seconds,
                      label: Text(l10n.secondsLabel(seconds)),
                    ),
                  )
                  .toList(),
              selected: <int>{widget.refreshIntervalSeconds},
              onSelectionChanged: (selection) {
                widget.onRefreshIntervalChanged(selection.first);
              },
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
          ],
        ),
      ),
    );
  }
}
