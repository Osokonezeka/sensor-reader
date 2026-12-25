import 'package:flutter/material.dart';

import '../services/background_sync_service.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  final StorageService storageService;
  final ThemeMode themeMode;
  final int refreshIntervalSeconds;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<int> onRefreshIntervalChanged;

  const SettingsScreen({
    super.key,
    required this.storageService,
    required this.themeMode,
    required this.refreshIntervalSeconds,
    required this.onThemeModeChanged,
    required this.onRefreshIntervalChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update background sync schedule.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final mutedColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              'Appearance',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              segments: const <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto),
                  label: Text('System'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode),
                  label: Text('Light'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode),
                  label: Text('Dark'),
                ),
              ],
              selected: <ThemeMode>{widget.themeMode},
              onSelectionChanged: (selection) {
                widget.onThemeModeChanged(selection.first);
              },
            ),
            const SizedBox(height: 24),
            Text(
              'Refresh & Sync',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Live refresh interval while the app is open.',
              style: textTheme.bodySmall?.copyWith(color: mutedColor),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: StorageService.supportedRefreshIntervalsSeconds
                  .map(
                    (seconds) => ButtonSegment<int>(
                      value: seconds,
                      label: Text('${seconds}s'),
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
              title: const Text('Background sync (~15 min)'),
              subtitle: const Text(
                'Saves readings when closed while on your local network.',
              ),
              value: _backgroundSyncEnabled,
              onChanged: _toggleBackgroundSync,
            ),
          ],
        ),
      ),
    );
  }
}
