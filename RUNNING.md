# GeoAlarm — Running Instructions

## Prerequisites

| Requirement | Version |
|---|---|
| Flutter SDK | ≥ 3.11.0 |
| Dart SDK | ≥ 3.11.0 |
| Android device / emulator | API 21+ (Android 5.0+) |
| Android Studio | 2023+ (for Android toolchain) |

---

## 1. Install dependencies

```bash
flutter pub get
```

---

## 2. Run on a real Android device (recommended for geofencing)

Geofencing with background location requires a real device with GPS hardware.

```bash
flutter run --release
```

Use `--release` to test the actual background service behaviour; debug mode may suspend Dart isolates.

### Enable required permissions on the device after first launch

When prompted, or manually via **Settings**:

1. **Location → Allow all the time** (background access is mandatory)
2. **Battery optimization → Not optimised** for `GeoAlarm`
   - Settings → Apps → GeoAlarm → Battery → Unrestricted
3. **Notifications → Allow** (for alarm popups)
4. **Display over other apps** — some devices require this for full-screen alarm popup

---

## 3. Run on an Android emulator (for UI / flow testing)

```bash
flutter emulators --launch <emulator_id>
flutter run
```

To simulate GPS position in Android Emulator:
1. Open **Extended Controls** (three-dot menu)
2. Go to **Location**
3. Set a latitude/longitude and click **Set Location**

---

## 4. Running unit tests

```bash
flutter test test/geofence_test.dart
```

Run all tests:

```bash
flutter test
```

---

## 5. Check for analysis issues

```bash
flutter analyze lib/
```

---

## 6. Key architecture notes

### Navigation flow (first launch)
```
main() async init
  └─→ OnboardingPage   (only on first launch)
        └─→ PermissionsPage
              └─→ HomePage
```

### How the geofence loop works

```
BackgroundAlarmService (foreground service, runs even when app is closed)
  └─ Timer every 15 s
       └─ get current GPS position
            └─ for each active alarm
                 └─ for each pending stop
                      └─ Haversine distance < radius?
                           └─ TriggerTracker (requires 2 consecutive hits)
                                └─ showAlarmNotification() + invoke('alarm_triggered')
                                      └─ AlarmRingingPage opens (full-screen intent)
```

### Hive box layout

| Box | TypeId | Purpose |
|---|---|---|
| `alarms` | 0 | `AlarmHiveModel` |
| — | 1 | `AlarmStopHiveModel` |
| — | 2 | `AlarmSettingsHiveModel` |

---

## 7. Customising alarm sound

Place an `.mp3` or `.ogg` file inside `assets/sounds/` and add it to `pubspec.yaml`:

```yaml
flutter:
  assets:
    - assets/sounds/alarm.mp3
```

Then pass the asset path when creating an `AlarmSettings` object.

---

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| Alarm doesn't fire in background | Grant "Battery: Unrestricted" and "Location: Always" |
| Notification doesn't appear | Grant notification permission; check channel "geo_alarm_channel" in Settings |
| Full-screen intent not shown | Enable "Display over other apps" for GeoAlarm |
| Service stops after reboot | Ensure `RECEIVE_BOOT_COMPLETED` permission was granted; check logcat for BootReceiver |
| `flutter pub get` fails | Run `flutter clean && flutter pub get` |
