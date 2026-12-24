# Sensor Reader: agent rules

This file is always active. Apply it to every task, without being reminded.
**Before starting any work**, update the repository to the latest version (see step 1 in section 2).
Tasks arrive as Scrum user stories with acceptance criteria.
The acceptance criteria are the definition of "done".

## 1. Project

- A cross-platform mobile app (**Android & iOS**) built with **Flutter (Dart)**, ready to be packaged for release (`flutter build apk` / `flutter build appbundle` / `flutter build ipa`).
- Purpose: connect to a sensor gateway/hub over the local network by **IP address** (and optional port) via HTTP, fetch node and sensor readings, and display them on the device screen.
- Keep dependencies minimal: rely on the Flutter SDK, Dart standard library (`dart:io`, `dart:convert`), and only lightweight, well-maintained packages when needed (e.g. `http` for REST requests, `shared_preferences` for local persistence). Do not add heavy state-management frameworks or unnecessary third-party libraries unless a story explicitly requires them.
- Code (file names, classes, variables, functions, comments, commits, branches) in **English**.
- The project is meant to support teamwork, so the code should be simple, readable, and split into small files (models, services, screens, widgets).

### API contract & domain rules

The gateway exposes an HTTP JSON API at `http://<ip>:<port>` with the following endpoints:

- `GET /api/status` – gateway status / health check
- `GET /api/nodes` – returns all nodes and their latest sensor readings
- `GET /api/nodes/<id>` – returns a single node by its `node_id`

Example `GET /api/nodes` response:

```json
{
  "nodes": {
    "G0zwXV": {
      "sensors": {
        "jv11hk": [
          {
            "unit": "",
            "type": 106,
            "raw": 6125,
            "value": 61.25
          }
        ]
      },
      "age_s": 1,
      "seq": 0,
      "rssi_dbm": -79,
      "updated_at": 4616,
      "vbat_v": 4,
      "snr_db": 12,
      "node_id": "G0zwXV"
    }
  }
}
```

Key fields and thresholds:
- `node_id` (`String`): immutable hardware/protocol identifier (e.g. `"G0zwXV"`). The app may allow storing a custom local display name (alias) per `node_id` in local storage, while always keeping `node_id` unchanged.
- `age_s` (`int`): seconds elapsed since the node last refreshed.
- `vbat_v` (`double`): battery voltage — **`4.2 V` = full (100%)**, **`3.5 V` = minimum (0%)**.
- `snr_db` (`double`): signal strength (SNR) — **`15 dB` = max**, **`7 dB` = minimum acceptable**.
- `sensors`: map of `<sensor_id>` to a list of readings (`unit`, `type`, `raw`, `value`).

## 2. Procedure after a task is pasted

Follow these steps in order and do not ask clarifying questions. When something is missing, make a reasonable assumption and list it in the report.

1. **Update the repository.** Before starting any work, run `git status`. If there are uncommitted changes, stop and ask what to do with them. Otherwise, update to the latest version with `git switch main` and `git pull`. If updating fails (e.g. conflicts or network/auth error), stop and tell the developer.
2. **Understand the task.** Extract the story number (e.g. S3) and the acceptance criteria. Plan which files from section 3 you will change. If the story depends on one that is not done yet (e.g. the core API client from S1 is missing), stop and tell the developer.
3. **Create a new branch** from `main`: `feature/<short-description-in-english>`, e.g. `feature/S3-fetch-nodes`. Never work on `main`.
4. **Implement** only what is in the task, following sections 3-5. Do not add extra features. Always handle network errors and timeouts gracefully so the app never crashes when the gateway is unreachable.
5. **Check quality:** run `dart format .`, then `flutter analyze`, `dart format --output=none --set-exit-if-changed .`, and `flutter test`. Fix everything until they pass without errors.
6. **Verify the criteria.** If you have access to an emulator, simulator, or connected device, check the key scenarios yourself. Mentally walk through every acceptance criterion, including offline/unreachable IP edge cases.
7. **Send the developer a report** in the format below and **stop**. Do not commit or push until the developer replies.
8. **After approval ("yes", "push", "ok")** do section 6 (commit, push, pull request) completely on your own. After feedback ("it doesn't work", "change...") fix the code on the same branch and repeat steps 5-7.

### Report format (step 7)

Write in English, short and concrete.

```text
## Done: <story title>
Branch: `<branch-name>` (not pushed yet)

### What changed
- `<path>` – <one sentence on what was added or changed>

### Assumptions
- <assumptions you made, or "none">

### How to test
1. Run `flutter pub get` (if dependencies changed) and launch the app on a device or emulator: `flutter run`.
2. Ensure the device is on the same network as the gateway (or start a local mock server serving `/api/nodes`).
3. <concrete step in the app>
   Expected result: <what should happen>
(one scenario per acceptance criterion, plus edge cases like invalid IP, timeout, or empty nodes)

### Acceptance criteria
- [x] <criterion, verified>
- [ ] <criterion that could not be verified, with the reason>

### Automated checks
- analyze: <ok / errors>   format: <ok / errors>   tests: <ok / errors>

Should I push the changes to GitHub and open a pull request? (yes / no / changes)
```

Note on networking: on an Android Emulator, a mock server running on the host machine's `localhost` is reachable at `10.0.2.2`. Keep required network permissions in mind (`INTERNET` and cleartext HTTP traffic in `AndroidManifest.xml` for non-HTTPS local gateways; `NSLocalNetworkUsageDescription` in `Info.plist` on iOS).

## 3. File structure

Keep the codebase small, modular, and easy to navigate. Place all application code under `lib/` and tests under `test/`:

```text
lib/
  main.dart                   # App entry point, MaterialApp setup, theme, initial route
  models/
    node.dart                 # Node model (node_id, age_s, vbat_v, snr_db, rssi_dbm, sensors)
    sensor_reading.dart       # Single reading model (unit, type, raw, value)
    gateway_config.dart       # Saved gateway IP/port configuration
  services/
    api_client.dart           # HTTP client for /api/status, /api/nodes, /api/nodes/<id>
    storage_service.dart      # Local persistence (gateway IP, custom node aliases)
  screens/
    home_screen.dart          # Main screen listing nodes and their live sensor readings
    node_detail_screen.dart   # Detailed view for a single node (and alias editing)
    settings_screen.dart      # Gateway IP/port configuration screen
  widgets/
    node_card.dart            # Reusable UI card showing node status, battery, SNR, age, readings
test/
  models/                     # Unit tests for JSON parsing and battery/SNR threshold helpers
  services/                   # Unit tests for API client & storage (using mocks, no real network)
  widgets/                    # Basic widget tests for key screens/components
```

- Only create files that are actually needed for the current story. Do not add empty placeholder files.
- Keep each file focused on a single responsibility (aim for under 200 lines per file).

## 4. Coding conventions

- **Language & naming:** All identifiers, file names, comments, and UI strings (unless a story asks for localization) in English. Use `snake_case` for file names, `UpperCamelCase` for classes/enums, and `lowerCamelCase` for variables/functions.
- **State management:** Use Flutter's built-in primitives (`StatefulWidget`, `ValueNotifier`, `ChangeNotifier`) rather than adding external state-management libraries.
- **Networking & resilience:**
  - Always set explicit timeouts on HTTP requests (e.g. 3–5 seconds).
  - Validate IP addresses and port ranges (`1–65535`) before attempting a connection.
  - Catch network and parsing exceptions (`SocketException`, `TimeoutException`, `FormatException`, non-200 HTTP responses) and surface a clear, user-friendly error state in the UI.
- **No magic values:** Extract constants (battery min/max `3.5`/`4.2`, SNR min/max `7`/`15`, default ports, timeout durations, polling intervals) into named constants.
- **Build readiness:** Do not break `flutter build apk` or `flutter build ios --no-codesign`. Any new platform permission (e.g. `INTERNET`, cleartext HTTP, local network access) must be documented in the report.

## 5. Testing and quality

- Every new model or service function that parses `/api/nodes` JSON, validates input, or computes battery/SNR status should have unit tests in `test/`.
- Tests must be **deterministic and offline**: mock HTTP responses instead of connecting to real IP addresses.
- Before reporting a task as done, all three commands must pass with zero warnings or errors:
  1. `dart format .` (and verify with `dart format --output=none --set-exit-if-changed .`)
  2. `flutter analyze`
  3. `flutter test`

## 6. Commits, push, and Pull Request (step 8)

Run this section **only after** the developer approves the report from step 7.

1. **Review changes:** Run `git status` and `git diff --stat` to ensure no unintended files (e.g. build artifacts, `.env`, IDE configs) are included.
2. **Commit:** Stage all relevant files and create a clear commit message referencing the story number:
   - Format: `<story-number>: <short imperative description in English>`
   - Example: `S3: fetch and display nodes from /api/nodes`
3. **Push:** Push the feature branch to origin:
   ```bash
   git push -u origin <branch-name>
   ```
4. **Open a Pull Request:** Create a PR targeting `main` using GitHub CLI (`gh pr create`):
   - **Title:** `<story-number>: <story title>`
   - **Body:** Include a short summary of changes, the checked acceptance criteria list, and the "How to test" steps from the report.
   - If `gh` is not installed or not authenticated, tell the developer the branch is pushed and provide the exact PR title and description so they can open it in the browser.
5. **Never merge** the PR yourself and never push directly to `main`.
