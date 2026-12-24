# Sensor Reader

A cross-platform **Flutter** mobile app (**Android & iOS**) for connecting to local [ONet](https://github.com/Kinggred/ONet) sensor gateways over HTTP, viewing live node telemetry, and tracking historical readings locally on your phone.

## Features

- **Multiple named gateways:** Add, edit, delete, and test connections (`GET /api/status`) for multiple gateway IP addresses/ports with inline IPv4 and port validation.
- **Overview Home screen:** Fetches all nodes from all saved gateways in parallel (`GET /api/nodes`), highlights primary readings (`°C`, `%RH`, `hPa`), shows battery %, SNR signal quality, and age since last update.
- **Live & background updates:** Auto-refreshes every **5 seconds** while the app is open (with a play/pause toggle and pull-to-refresh). Optional **background sync (~15 min)** via `workmanager` on Android (opportunistic `BGTaskScheduler` on iOS) saves readings when the app is closed while on the local network.
- **Node detail screen:** View full telemetry (`vbat_v` + %, `snr_db` + status, `rssi_dbm`, `age_s`, `seq`, `updated_at`), complete sensor list, and set/clear a custom local alias (leaving immutable `node_id` unchanged).
- **Local SQLite history & charts:** Stores readings locally in SQLite (deduplicated by `updated_at` and `seq`) with interactive `fl_chart` line charts for **1D / 3D / 7D / 30D**, touch tooltips, and Min / Avg / Max stats.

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

- `GET /api/status` – connectivity/health check
- `GET /api/nodes` – map of all nodes and latest sensor readings
- `GET /api/nodes/<id>` – single node by `node_id`

Key thresholds:
- **Battery (`vbat_v`):** `3.5 V` = 0%, `4.2 V` = 100% (clamped)
- **Signal (`snr_db`):** `>= 15 dB` excellent, `7–14.9 dB` acceptable, `< 7 dB` poor

> **Note:** The ONet gateway currently stores only the latest packet per node in RAM, so phone-only polling (including background sync) cannot recover readings missed while the phone is off the local Wi-Fi or between sync runs.

## Project Structure

```text
lib/
  main.dart                         # App entry point, storage/history/sync setup
  models/
    gateway_config.dart             # Gateway config + IPv4/port validation
    historical_reading.dart         # SQLite history row model
    node.dart                       # Node JSON parsing (float-safe for ONet)
    node_health.dart                # Battery % and SNR quality helpers
    sensor_reading.dart             # Reading model + registry unit fallback
    sensor_registry.dart            # Sensor type -> name & unit registry
  services/
    api_client.dart                 # HTTP client (4s timeout, error handling)
    background_sync_service.dart    # WorkManager periodic sync (~15 min)
    history_service.dart            # SQLite persistence & 1/3/7/30-day queries
    storage_service.dart            # SharedPreferences (gateways, aliases, sync)
  screens/
    home_screen.dart                # Multi-gateway overview + 5s auto-refresh
    gateways_screen.dart            # Manage gateways + background sync toggle
    node_detail_screen.dart         # Telemetry, alias editor, history charts
  widgets/
    gateway_form_dialog.dart        # Add/edit gateway dialog + Test Connection
    node_card.dart                  # Node summary card
    sensor_chart.dart               # Line chart + Min/Avg/Max + tooltips
test/
  models/                           # Unit tests for models and helpers
  services/                         # Mocked API, storage, history, sync tests
  widgets/                          # Widget tests for screens and charts
```

## Local Setup & Build

### Prerequisites
- Flutter SDK (stable, Dart 3+)
- Android SDK / JDK 17 (for Android builds) or Xcode on macOS (for iOS builds)

### Common commands
```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --no-fatal-infos
flutter test
```

### Build Android release APK
```bash
flutter build apk --release
```
The output APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

> **Windows + OneDrive tip:** If OneDrive locks files inside `build/` (`AccessDeniedException`), copy the project outside OneDrive (e.g. `C:\Temp\sensor-reader-build`, excluding `build/` and `.dart_tool/`) and run the build there.

### Platform permissions
- **Android (`android/app/src/main/AndroidManifest.xml`):** `INTERNET`, `usesCleartextTraffic="true"`, display name `Sensor Reader`.
- **iOS (`ios/Runner/Info.plist`):** `NSLocalNetworkUsageDescription`, `NSAllowsLocalNetworking`, `UIBackgroundModes` (`fetch`), `BGTaskSchedulerPermittedIdentifiers`, display name `Sensor Reader`.
