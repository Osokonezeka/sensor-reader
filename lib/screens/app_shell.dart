import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/api_client.dart';
import '../services/history_service.dart';
import '../services/storage_service.dart';
import 'gateways_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  final StorageService storageService;
  final HistoryService? historyService;
  final ApiClient? apiClient;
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

  const AppShell({
    super.key,
    required this.storageService,
    this.historyService,
    this.apiClient,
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
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const int _homeTabIndex = 0;
  static const int _gatewaysTabIndex = 1;

  late final ApiClient _apiClient;
  late final bool _ownsApiClient;
  int _selectedIndex = _homeTabIndex;
  int _restoreVersion = 0;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? ApiClient();
  }

  @override
  void dispose() {
    if (_ownsApiClient) {
      _apiClient.close();
    }
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) {
      return;
    }
    setState(() {
      _selectedIndex = index;
    });
  }

  void _handleBackupRestored() {
    setState(() {
      _restoreVersion++;
    });
    widget.onBackupRestored?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: IndexedStack(
        key: ValueKey<int>(_restoreVersion),
        index: _selectedIndex,
        children: <Widget>[
          HomeScreen(
            storageService: widget.storageService,
            apiClient: _apiClient,
            historyService: widget.historyService,
            refreshInterval: Duration(seconds: widget.refreshIntervalSeconds),
            autoRefreshEnabled: widget.autoRefreshEnabled,
            isActiveTab: _selectedIndex == _homeTabIndex,
            onManageGateways: () => _selectTab(_gatewaysTabIndex),
          ),
          GatewaysScreen(
            storageService: widget.storageService,
            apiClient: _apiClient,
          ),
          SettingsScreen(
            storageService: widget.storageService,
            historyService: widget.historyService,
            themeMode: widget.themeMode,
            autoRefreshEnabled: widget.autoRefreshEnabled,
            keepScreenAwake: widget.keepScreenAwake,
            refreshIntervalSeconds: widget.refreshIntervalSeconds,
            locale: widget.locale,
            onThemeModeChanged: widget.onThemeModeChanged,
            onAutoRefreshChanged: widget.onAutoRefreshChanged,
            onKeepScreenAwakeChanged: widget.onKeepScreenAwakeChanged,
            onRefreshIntervalChanged: widget.onRefreshIntervalChanged,
            onLocaleChanged: widget.onLocaleChanged,
            onBackupRestored: _handleBackupRestored,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.router_outlined),
            selectedIcon: const Icon(Icons.router),
            label: l10n.navGateways,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
