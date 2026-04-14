# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
flutter pub get          # Install dependencies
flutter run              # Run on connected device/emulator
flutter run -d chrome    # Run on web
flutter test             # Run all tests
flutter test test/geofence_test.dart  # Run a single test file
flutter analyze          # Static analysis
```

## Architecture

**Feature-first structure** under `lib/`:
- `core/` — Shared providers, services, utils, constants
- `features/` — Vertical slices: `alarms`, `home`, `onboarding`, `permissions`, `settings`

Each feature follows: `data/` (Hive models + repository) → `domain/` (entities) → `presentation/` (pages + Riverpod providers).

### State Management (Riverpod)
- `alarmListProvider` — `AsyncNotifierProvider` for alarm CRUD backed by Hive
- `alarmTriggeredProvider` — `StreamProvider` receiving trigger events from the background service
- `appSettingsProvider` — `StateNotifierProvider` for theme, locale, audio preferences

### Background Service
`lib/core/services/background_alarm_service.dart` runs in a separate Dart isolate via `flutter_background_service`. It continuously polls the device location and compares it against active alarm stops. Trigger events are emitted as a stream consumed by the main isolate. On Android it runs as a foreground service; on iOS it uses background task callbacks.

### Navigation
Plain `Navigator.push(MaterialPageRoute(...))` — no routing library. The initial route is determined in `main.dart` based on onboarding/permissions state.

### Data Layer
Alarms are persisted in Hive with manual `TypeAdapter` implementations. `AlarmRepositoryImpl` wraps a Hive box for CRUD. `PreferencesService` uses `shared_preferences` for user settings.

### Key Domain Concepts
- **Alarm** — has a list of `AlarmStop`s (each with lat/lng + radius) and `AlarmSettings`
- **AlarmStop** — a geographic point the user must pass through; tracks triggered state
- **TriggerTracker** (`lib/core/utils/`) — debounces geofence entry using consecutive location readings to avoid false triggers
- Distance calculations use the Haversine formula in `DistanceUtils`

### Maps
`flutter_map` with OpenStreetMap tiles — no API key required.

### Localization
English and Spanish (`en`/`es`) via `flutter_localizations` and the `intl` package.
