# Sensor Reader

A cross-platform **Flutter** mobile app (**Android & iOS**) for connecting to local [ONet](https://github.com/Kinggred/ONet) sensor gateways over HTTP, viewing live node telemetry, receiving threshold alerts, and tracking historical readings locally on your phone.

## Features

- **Bottom navigation shell:** Material 3 `NavigationBar` with **Home**, **Gateways**, and **Settings** tabs.
- **Multiple named gateways & LAN scanner:** Add, edit, delete, and test connections (`GET /api/status`) for multiple gateway IPv4 addresses/ports with inline validation. Built-in **Scan network** dialog detects your local `/24` Wi-Fi subnet (`dart:io` `NetworkInterface.list()`) and discovers responding gateways concurrently with one-tap pre-filled adding and cancellation support.
- **Overview Home screen:**
  - Fetches all nodes from all saved gateways in parallel (`GET /api/nodes`) with pull-to-refresh and clear offline gateway error banners (red `Retry` button).
  - **Offline node cache:** Persists the last known node snapshot per gateway and renders stale/dimmed cards (showing `Stale • <age>`) on startup or when offline, so saved historical charts remain accessible without Wi-Fi.
  - **Trends & mini sparklines:** Shows a 30-minute trend arrow (`↗` / `↘` / `→` with `±0.2` deadband) on the primary reading chip and a minimal 3-hour `CustomPaint` sparkline underneath (breaking cleanly on gaps > 30 min).
  - **Drag-and-drop reordering & pin lock:** Long-press unlocked cards to reorder (`ReorderableListView`) and pin specific cards so they stay strictly fixed at their index. Custom order and lock state persist across restarts; new nodes appear at the bottom.
  - Color-coded battery levels (green > 50%, orange 20–50%, red < 20%) and SNR signal quality indicators.
- **Node detail screen:**
  - Top: prominent live sensor readings with battery, signal, and age summary chips.
  - Middle: interactive **History** line charts (`fl_chart`) for **1D / 3D / 7D / 30D** with touch tooltips, clean non-overlapping axis labels, automatic gap breaks (> 30 min), Min / Avg / Max stats, and one-tap **Export CSV** via the native share sheet (`timestamp_iso,node_id,sensor_id,sensor_name,value,unit`).
  - Bottom: collapsible **Technical details** section (`Node ID`, `Gateway`, `Gateway Address`, `RSSI`, `seq`, raw sensor values, and human-readable uptime).
  - Editable custom local alias (leaving immutable `node_id` unchanged).
- **Local alerts:** Configure optional per-node thresholds via the bell icon on Node Detail — sensor **Min / Max**, **Low battery (%)**, and **Inactivity (`age_s`)** with `15m / 30m / 60m` presets or custom minutes. Evaluated during both foreground refresh and background sync with an independent 30-minute cooldown per alert key (`flutter_local_notifications`).
- **Live & background updates:** Configurable auto-refresh toggle and interval (`5s / 10s / 30s`) in Settings. Optional **background sync (~15 min)** via `workmanager` on Android (opportunistic `BGTaskScheduler` on iOS) with persisted last-sync diagnostics (`OK` + count or error) and a direct Android shortcut to battery optimization settings.
- **Settings, localization & kiosk mode:**
  - Theme selector (`System`, `Light`, `Dark`) with dark-mode-safe contrast across cards, charts, and banners.
  - Multi-language support (**English** and **Polski**) via a Material 3 bottom sheet selector with flags (`🌐`, `🇬🇧`, `🇵🇱`).
  - **Keep screen awake** lifecycle-aware wakelock toggle (`wakelock_plus`) for desk/furnace live monitoring (enabled only in foreground, released on background/off).
- **History management & backup:**
  - **Data & Storage** section displays SQLite database file size (KB/MB) and total reading count.
  - Configurable retention policy (`30 days`, `90 days`, `365 days`, `Unlimited`) with automatic pruning at app startup and during background sync.
  - Clear history for a single node or all nodes with confirmation dialogs.
  - Versioned JSON **Export backup** and **Import backup** (`file_picker` + `share_plus`) covering gateways, aliases, alert rules, card order/locks, and app preferences with schema validation and immediate UI refresh on restore.

## Supported Sensor Types

Defined in `lib/models/sensor_registry.dart`:

| Type | Model | Unit |
| --- | --- | --- |
| `101` | ATH20 | `°C` |
| `102` | ATH20 | `%RH` |
| `103` | BMP280 | `°C` |
| `104` | BMP280 | `hPa` |
| `106` | DS18B20 | `°C` |
| other | `Sensor #<type>` | JSON `unit` (or `""`) |

## Gateway API Contract

The app expects HTTP JSON endpoints at `http://<ip>:<port>`:

- `GET /api/status` – connectivity/health check (also used by the LAN scanner)
- `GET /api/nodes` – map of all nodes and latest sensor readings
- `GET /api/nodes/<id>` – single node by `node_id`

Key thresholds:
- **Battery (`vbat_v`):** `3.5 V` = 0%, `4.2 V` = 100% (clamped)
- **Signal (`snr_db`):** `>= 15 dB` excellent, `7–14.9 dB` acceptable, `< 7 dB` poor

> **Note:** The ONet gateway currently stores only the latest packet per node in RAM, so phone-only polling (including background sync) cannot recover readings missed while the phone is off the local Wi-Fi or between sync runs.

## Project Structure

```text
lib/
  main.dart                         # Entry point, startup setup, wakelock lifecycle
  l10n/                             # EN & PL ARB files and localization classes
  models/
    alert_rule.dart                 # Threshold/inactivity rules & cooldown evaluator
    gateway_config.dart             # Gateway config + IPv4/port validation
    historical_reading.dart         # SQLite history row model
    node.dart                       # Node JSON parsing & serialization (ONet float-safe)
    node_health.dart                # Battery %, SNR quality, and uptime formatting
    node_order.dart                 # Saved order sorting & lock-preserving reorder
    sensor_reading.dart             # Reading model + registry unit fallback
    sensor_registry.dart            # Sensor type -> name & unit registry
    trend.dart                      # Primary sensor selector & 30-min trend math
  services/
    api_client.dart                 # HTTP client (4s timeout, typed error codes)
    background_sync_service.dart    # WorkManager periodic sync (~15 min) + diagnostics
    backup_service.dart             # Versioned JSON backup export/import & validation
    battery_settings_service.dart   # Android MethodChannel to battery optimization settings
    csv_exporter.dart               # RFC 4180 CSV builder & share-sheet export
    history_service.dart            # SQLite storage, queries, pruning, stats, clear
    network_scanner.dart            # /24 LAN discovery scanner with cancellation
    notification_service.dart       # Local notifications & headless EN/PL formatting
    storage_service.dart            # SharedPreferences persistence (config, cache, prefs)
    wakelock_service.dart           # Safe wakelock_plus wrapper
  screens/
    app_shell.dart                  # Material 3 NavigationBar shell
    home_screen.dart                # Multi-gateway overview, cache, reorder, trends
    gateways_screen.dart            # Manage gateways + LAN scanner trigger
    node_detail_screen.dart         # Live summary, charts, CSV, alerts, tech details
    settings_screen.dart            # Theme, language sheet, sync, storage, backup, kiosk
  widgets/
    gateway_form_dialog.dart        # Add/edit gateway dialog + Test Connection
    health_colors.dart              # Light/dark battery & signal color helpers
    mini_sparkline.dart             # Lightweight 3h CustomPaint sparkline
    network_scan_dialog.dart        # LAN scan progress & discovered device picker
    node_alerts_dialog.dart         # Battery, inactivity, and per-sensor alert editor
    node_card.dart                  # Node summary card with pin lock & trend/sparkline
    sensor_chart.dart               # Interactive fl_chart line chart + Min/Avg/Max
test/
  models/                           # Unit tests for models, alerts, order, trends
  services/                         # API, storage, history, sync, CSV, backup, scanner, notifications
  widgets/                          # Widget tests for shell, Home, Gateways, Detail, Settings, charts
```

## Local Setup & Build

### Prerequisites
- Flutter SDK (stable, Dart 3+)
- Android SDK (API 37, core library desugaring enabled) / JDK 17 for Android builds, or Xcode on macOS for iOS builds

### Common commands
```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test
```

### Build Android release APK
```bash
flutter build apk --release
```
The output APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

> **Windows + OneDrive tip:** If OneDrive locks files inside `build/` (`AccessDeniedException`), copy the project outside OneDrive (e.g. `C:\Temp\sensor-reader-build`, excluding `build/`, `.dart_tool/`, and `.git/`) and run the build there.

### Platform permissions
- **Android (`android/app/src/main/AndroidManifest.xml`):** `INTERNET`, `POST_NOTIFICATIONS`, `usesCleartextTraffic="true"`, display name `Sensor Reader`.
- **iOS (`ios/Runner/Info.plist`):** `NSLocalNetworkUsageDescription`, `NSAllowsLocalNetworking`, `UIBackgroundModes` (`fetch`), `BGTaskSchedulerPermittedIdentifiers`, display name `Sensor Reader`.
