# Bottle • mobile companion

The same Flutter source runs on Android, iOS and macOS. It connects to the ESP32 base over BLE using bottle protocol v2. The app follows the system appearance and switches to side navigation on wider screens.

## Running on Android and iOS

From this directory with Flutter on PATH, run `flutter pub get`, `flutter analyze` and `flutter test`. The tested toolchain is Flutter 3.50.0 and Dart 3.14.0. Use `flutter devices` and `flutter run -d DEVICE_ID` for development.

- **Android** — `flutter build apk --release` creates `build/app/outputs/flutter-apk/app-release.apk`. The current project uses the debug key for local testing. Configure your own release signing before distribution. Allow nearby-device access on first scan. Earlier Android versions may ask for location access.
- **iPhone simulator** — On macOS with Xcode and a simulator runtime, run `./tool/build_ios.sh --simulator --debug`. This creates `build/ios/iphonesimulator/Runner.app`. The helper points Dart native hooks at Xcode for this build without changing system preferences. Set DEVELOPER_DIR if Xcode lives elsewhere.
- **iPhone hardware** — `./tool/build_ios.sh --release --no-codesign` checks device compilation only. Open `ios/Runner.xcworkspace` in Xcode, select the Runner target, choose a signing team and available bundle ID, then run on an authorized iPhone. The deployment target is iOS 15. A simulator build cannot run on a phone. Flutter 3.50 registers the native integration_test plugin on iOS even in release builds. The entry point is lib/main.dart. On Android, use normal dependency resolution when switching between debug and release so the generated plugin list stays current.

## Using the redesigned app

1. Power the base, select **Find my bottle** and confirm the device. The Bluetooth button at the top opens connection controls. Automatic reconnect requires **Remember this bottle**.
2. Jump to **Clock**, **Scale**, **Schedule** or **Phone** from Setup. Tare with an empty tray and calibrate with a known mass. The optional **Check accuracy** tool compares five fresh reported readings against a known reference. Error is mean minus reference. Spread is highest minus lowest. Try the same mass in the centre and near each edge. This check makes no calibration writes. Lifting and returning the mass can affect the firmware’s drink estimates, so run it before normal use.
3. Select a phone to enable the firmware’s Classic presence checks. For initial discovery on the same handset, start the search and briefly open the handset’s Bluetooth settings. Return to Bottle and confirm the identity. A BLE connection alone never proves phone presence.
4. On Home, set a personal goal if desired. Goals are optional, app-wide and independent of bottle capacity and reminder settings. **Enable history** explicitly opts in for one bottle. The app keeps the latest observed total per bottle-local date across a seven-day window ending on the last valid reading. A blank day means no reading. The app cannot recover missed days or see later drinks while disconnected. It never adds up repeated snapshots. The history card’s delete control stops recording and removes history without forgetting reconnect preferences.
5. Use the time pickers or type 24-hour times. Choose an interval preset or enter your own. Equal times disable reminders. The settings save controls appear when a field changes. A rejected or mismatched readback leaves the draft open. Mute on Home changes the bottle’s persistent sound setting after confirmation.

## Physical acceptance checks

Before relying on reminders, test first-run permission denial and retry, a cold start, manual reconnect, disconnect during a write, locked-screen Classic checks on each intended handset, an overnight schedule, a day rollover and a controlled weight change on each tray. A successful app build cannot verify the radio or sensor. The app does not change the ESP32 firmware.


## Open the normal standalone Mac app

Use the Release bundle, not the Debug bundle that integration tests overwrite:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer ~/flutter/bin/flutter build macos --release --target lib/main.dart
open build/macos/Build/Products/Release/bottle_tester.app
```

An integration-test build in `build/macos/Build/Products/Debug/` can show a blank window when opened directly because it is a test runner, not the normal app entry point. Rebuild with the explicit normal target above.

## Run for development

```bash
export PATH="$HOME/flutter/bin:$PATH"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd bottle_tester
flutter pub get
flutter run -d macos
```

Flash protocol v2 firmware first. See `../docs/PROTOCOL.md` for the shared contract. Legacy text-command firmware is not supported.

## Everyday use

- **Home:** find and explicitly connect to your bottle, see live daily water, last sip, scale status, next check and connection health. Weight-based water totals are estimates, not medical measurements.
- **Setup:** choose a fixed UTC offset; sync from internet via up to four 2.4 GHz Wi-Fi networks, or explicitly use the app clock fallback. Tare the **empty base**, then calibrate with a known reference weight. Choose your reminder window and interval. Firmware factory schedule is **10:00–23:00, every 30 minutes**, but the app reads the actual device values rather than assuming these defaults.
- **Settings:** independent sip-reminder and missing-bottle colors, sound, persistent sound mute (lights still work), away timeout, beep delay, whole-gram sip threshold and scale settling time. Edits are drafts until saved. Pending writes and failures are visible; completion requires an ACK and fresh status readback.
- **Advanced:** all reported NVS keys (including unknown/new keys), effective values versus actual persistence, optional/legacy/unreported classifications, raw/live status, confirmed Classic target clear (BLE peer remains diagnostic), and bounded sanitized command/event logs. Unstored usable defaults are not faults. Tare/calibration are required scale setup values; `classic_mac` is required for alerts, `classic_name` is optional. BLE peer/Wi-Fi/baseline/legacy keys are optional/diagnostic.

**Wi-Fi setup:** use **Search networks** to discover 2.4 GHz networks from the bottle’s location, strongest signal first with security labels. Select a name, enter its password, then explicitly **Save and sync**. Searching/selection never saves or connects; changing the name clears the previous draft password. **Hidden / manual network** expands exact-name entry. Retry near the router if the list is empty or search fails; 5 GHz-only networks are unsupported. Scan results are published only after the matching ACK and `wifi.scan` result, in either order, with a **25-second** deadline. Search is unavailable during an existing command or internet sync. See `../docs/WIFI_SCAN.md` for the additive contract.

Wi-Fi names/passwords retain spaces and UTF-8; credentials use JSON rather than a space-delimited command. Empty password means an open network. Saving Wi-Fi is not evidence of internet success: only a later `wifi_state: synced` confirms internet time. Wi-Fi errors remain visible. The UTC offset is fixed, not an IANA timezone; update it for daylight saving changes.

## Classic phone setup

On mobile, start **Search phones** in Setup and open the target phone’s **system Bluetooth settings** for first discovery. The ESP32 performs Classic inquiry. On macOS the existing native Classic search is used by default. Results show names (including clearly labelled unnamed devices), RSSI and secondary diagnostic addresses. There is no manual MAC field. Up to 8 unique strongest results are shown. An empty scan is valid and never selects anything.

Tap your intended phone, check the exact displayed name/address and explicitly confirm **Save Classic phone** or **Replace Classic phone**. The app sends only `address` and the current completed `scan_id`; stale/other-session discoveries cannot be selected. Selection is never automatic. Saving verifies status readback, clears old reachability, and is **not** proof of presence. **Check selected phone** waits for both a correlated positive ACK and `phone.probe` result, in either order, with a 30-second deadline (same for `phone.scan`). Busy, malformed, negative ACK, radio errors, timeouts and link loss never imply presence. **Clear selected Classic phone** requires confirmation and verifies readback; it removes only the Classic target, not the BLE diagnostic peer, Wi-Fi or calibration.

Presence remains always-on/read-only. Alerts need a fresh targeted Classic remote-name reply; manual positive checks do not authorize later alerts. Home distinguishes **app BLE link (configuration only)** from **selected phone Classic presence**. `phone_mac` is now the selected Classic target, `phone_name` its label, and `app_peer_mac` the separate raw BLE peer diagnostic. Legacy BLE-only status never establishes Classic presence. No target means actionable setup and no alerts. Target persists in NVM, but reboot requires a new reachability check. There is no BLE disconnect grace or requirement to keep the app open.

Targeted Classic remote-name checks were hardware-tested on ESP with a **locked Samsung phone in the background**. **iPhone hardware testing is pending; compatibility is not universal.** First discovery can require the Bluetooth settings screen even when subsequent checks do not. See `../docs/CLASSIC_PRESENCE_PROTOCOL.md`.

## BLE and privacy

- Notification subscription is established before commands. Incoming bytes reassemble through newline (4 KiB bound, UTF-8 safe, malformed/oversized frame recovery).
- Exactly one request at a time; serial ≤20-byte GATT writes bounded by MTU. Matching request IDs and positive ACKs are required. Default ACK deadline is **15 seconds**; complete NVS dump deadline is **30 seconds**. Status commands require both ACK and snapshot; NVS requires ACK and `nvs.end`.
- Firmware pushes status every two seconds. A two-second watchdog requests a snapshot after two missing pushes and marks stale data after six seconds.
- Lost/failing/canceled connections clean up subscriptions, pending commands and timers. Scanning never claims a peer. Reconnect is opt-in for an exact remembered bottle: once at launch and at most one retry following loss, not an infinite scan/connect loop. Manual disconnect cancels retries.
- Connecting may capture a raw BLE peer for diagnostics only. It never configures Classic presence or establishes ownership. Only connect to your intended bottle.
- `settings.presence_enabled` remains read-only `true`; attempts to write it (even `true`) are rejected. Never infer presence from an app connection or a saved identity.
- Passwords/identity keys are never read back or logged. Native/Dart FlutterBluePlus packet logging is disabled before BLE operations because its debug mode can expose raw GATT bytes. The optional daily goal, opt-in history (one bottle identifier and dated totals) and opt-in reconnect identifier/name use local SharedPreferences. The app has no cloud sync. Device backups may include these preferences. Wi-Fi credentials are not stored by the app.
- The existing `License.nonprofit` FlutterBluePlus setting is appropriate for this personal prototype. **Commercial distribution requires reviewing/purchasing the plugin's commercial license** and selecting its commercial license mode.

## Verification (no hardware)

```bash
dart format lib test integration_test
flutter analyze
flutter test
flutter build macos --debug
```

`BottleTransport` and `SessionStore` are injectable. Unit/widget tests use an in-memory peer, not platform Bluetooth, and cover framing, ACK rejection/correlation/timeouts, queue ordering, NVS defaults, credentials/spaces, readback, lifecycle/reconnect, confirmation flows, and 390px/desktop layouts.

## Opt-in real BLE boundary test

**Do not run before flashing matching firmware and intentionally selecting the test bottle.** This test really connects and therefore triggers prototype peer capture. It never tares/calibrates, changes Wi-Fi, or clears identity. It reads status/NVS, scans Classic devices without selecting any identity, probes only an already configured target, runs a real non-saving Wi-Fi scan (an empty list is valid), checks signal ordering and unchanged saved network/credential metadata, checks safe diagnostic redaction, checks a negative ACK for an invalid command, and disconnects in `finally`.

```bash
flutter test integration_test/ble_hardware_test.dart -d macos \
  --dart-define=HARDWARE_TEST=true
```

It requires exactly one discovered candidate; with multiple bottles, add `--dart-define=BOTTLE_DEVICE_ID=<exact-platform-id>`. The test is skipped without `HARDWARE_TEST=true`. **Classic selection is off by default and never chooses the first/random discovered phone.** Persistent Classic selection/replacement requires BOTH `--dart-define=SELECT_CLASSIC_PHONE=true` and `--dart-define=CLASSIC_PHONE_ADDRESS=AA:BB:CC:DD:EE:FF` for your exact intended phone, which must appear in the current scan. This intentionally changes the saved target and is not automatically restored (restoration requires a new discovery and explicit confirmation). Leave the flag off for read-only identity testing. Optionally add `--dart-define=MUTATE_DEVICE=true` to toggle DND and restore its original value in `finally`; leave this off for read-only smoke testing. If the link is lost during restoration, the failure explains that manual restoration is needed. The test deliberately has no infinite reconnect behavior.
