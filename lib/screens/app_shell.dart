import 'package:flutter/material.dart';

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
  final int refreshIntervalSeconds;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<int> onRefreshIntervalChanged;

  const AppShell({
    super.key,
    required this.storageService,
    this.historyService,
    this.apiClient,
    required this.themeMode,
    required this.refreshIntervalSeconds,
    required this.onThemeModeChanged,
    required this.onRefreshIntervalChanged,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: <Widget>[
          HomeScreen(
            storageService: widget.storageService,
            apiClient: _apiClient,
            historyService: widget.historyService,
            refreshInterval: Duration(seconds: widget.refreshIntervalSeconds),
            isActiveTab: _selectedIndex == _homeTabIndex,
            onManageGateways: () => _selectTab(_gatewaysTabIndex),
          ),
          GatewaysScreen(
            storageService: widget.storageService,
            apiClient: _apiClient,
          ),
          SettingsScreen(
            storageService: widget.storageService,
            themeMode: widget.themeMode,
            refreshIntervalSeconds: widget.refreshIntervalSeconds,
            onThemeModeChanged: widget.onThemeModeChanged,
            onRefreshIntervalChanged: widget.onRefreshIntervalChanged,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.router_outlined),
            selectedIcon: Icon(Icons.router),
            label: 'Gateways',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
