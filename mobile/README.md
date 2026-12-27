# Smart Bottle

## Play update 1.1.0+3

This project retains the Android identity `com.mithunbabbira.smartbottle` and the Dart package `hydrate`. The original shared preferences, bottle pairing and drink history are used in place. No reset or migration is required.

Home supports system light and dark themes, an editable goal and a seven-day chart of logged drinks. Settings includes shortcuts, a passive five-reading reference check, and detailed controls for timing, lights and sip detection. Changing the reference during an accuracy check does not recalibrate the scale. A settings save requires a matching status response.

Android release signing reads the existing ignored `android/key.properties` or an external file selected by the Gradle property `smartBottleSigningProperties`. The release build checks the public upload certificate and fails if the configuration is missing or mismatched. Keep all credentials outside source control.

The upgrade test uses synthetic preferences captured by the version 2 writers at `6068c78`. It covers reconnect, a new sip, restart and CSV export. Hardware and Play-delivered upgrades still require device testing.

Phone app for the smart water bottle. One Flutter codebase for Android and iOS, using the same Bluetooth protocol as the Mac app in `bottle_tester`.

Flutter is the right fit here: the Mac app is already Flutter with `flutter_blue_plus`, and the bottle speaks one JSON protocol. A second native codebase would duplicate the framing, acknowledgements, and settings rules.

## What you can do

- See today’s water in a ring against a daily goal (default 2,200 ml, kept on the phone).
- See the live weight on the base while connected. When the bottle is away, Home says to connect before a weight is shown.
- See whether the bottle is connected, and its current mode in plain words. Outside the reminder hours this is **Night mode — reminders paused**.
- See the bottle’s clock, set it from this phone, change its fixed time zone, or ask Wi-Fi to fetch internet time. Each setting has an info button with a short explanation.
- Reconnect to the last bottle on its own, and retry a few times if the link drops.
- Set the daily goal, reminder spacing, quiet hours, bottle light, beep, and mute.
- Set the empty base, then save a known weight, with a short confirmation.
- Set the clock from the phone, or from a 2.4 GHz Wi-Fi network.
- Choose the phone the bottle looks for before it beeps.
- Keep a simple history of sips counted while the app is connected, see the last 7 days, and export 30 days as CSV.
- Get phone reminders during active hours. The bottle checks for the selected phone over Classic Bluetooth before an alert.

Everyday screens hide raw scale numbers, signal strength in dBm, and saved setup keys. Those sit under Settings → Advanced.

## What the designs showed that this app leaves out

The Stitch screens include controls the bottle cannot do. They are not in the app:

| Design control | Why it is not here |
| --- | --- |
| Log drink, quick adjust, +150 / +250 / +500 ml | Drinks are counted from weight on the bottle. There is no command to add millilitres. |
| Snooze 30 minutes | No snooze command. Mute the beep, or set quiet hours. |
| Battery percent and “days left” | Status does not include a battery reading. |
| Water temperature | Not in the status message. |
| “Scale Sync” as a separate product | A sip is just a drink the bottle already counted. |

## Setup

Flutter 3.50 (Dart 3.14) is what this project was created with. Android needs the SDK and a JDK 17. iOS needs Xcode selected as the active developer directory (`xcode-select` on this Mac may still point at the command-line tools).

```bash
export PATH="$HOME/flutter/bin:$PATH"
cd mobile
flutter pub get
flutter test
flutter build apk --debug
```

The debug APK is written to `build/app/outputs/flutter-apk/app-debug.apk`. The Android app compiles against SDK 37 because the notification and permission plugins require it. The first build may download that platform and the NDK.

iOS, once Xcode is selected:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
flutter build ios --no-codesign
```

Run on a phone with `flutter run -d <deviceId>`. Bluetooth and notifications need a real device; simulators will not talk to the bottle.

### Permissions

Android (`android/app/src/main/AndroidManifest.xml`): Bluetooth scan and connect, legacy Bluetooth for Android 11 and earlier, location only up to Android 11, and notification permissions. Scan is marked `neverForLocation`.

iOS (`ios/Runner/Info.plist`): `NSBluetoothAlwaysUsageDescription`, `NSBluetoothPeripheralUsageDescription`, and the `bluetooth-central` background mode.

Background Bluetooth on phones is limited. The bottle checks the selected phone independently of the BLE app connection. Phone notifications are separate. That background behaviour still needs a check on a real Android phone and iPhone.

## Protocol mapping

Service `6b6f7474-6c65-4001-b5a3-000000000001`. Write commands to `…4002…`, listen on `…4003…`. Messages are UTF-8 JSON objects ending in a newline, reassembled up to 4096 bytes, and written in chunks of at most 20 bytes. One command is in flight. `id` matches the acknowledgement. Passwords are not logged.

| App action | Command | Notes |
| --- | --- | --- |
| Connect | `status` | Requires `protocol` 2. Firmware pushes status about every 2 seconds. |
| Reminder hours, spacing, beep, mute, light | `settings` | `start_min` / `end_min` (equal disables), `interval_min` 1–240, `beep_type` 0–3, `dnd`, `color` and `reminder_color`. |
| Use this phone’s time | `time.set` | `epoch` plus `tz_min`, snapped to 15 minutes. |
| Search / save / forget Wi-Fi, sync time | `wifi.scan`, `wifi.add`, `wifi.remove`, `wifi.sync` | 2.4 GHz only. Password is sent once and not shown again. |
| Set empty bottle | `tare` | Confirmed in the app first. The bottle answers after it finishes, not immediately. |
| Save known weight | `calibrate` | `grams` from 1 to 10000. The empty base must already be set. |
| Search / choose / forget the nearby phone | `phone.scan`, `phone.select`, `phone.clear` | Classic Bluetooth presence. The address is not shown on the main screen. |
| Advanced → Read saved setup | `nvs` | Secret keys are shown only as `set` or `empty`. |

Home status is derived from fields the bottle already sends:

| What you see | Where it comes from |
| --- | --- |
| Connected / Not connected | App link, not a firmware field. |
| Night mode — reminders paused | `active` is false and `clock_valid` is true. `state` is often `paused`. |
| Set the time — reminders are paused | `clock_valid` is false. |
| Reminders paused — this phone isn't nearby | `state` is `paused` while `active` is still true. |
| Time for a sip, bottle off its base, measuring, waking up, scale needs a check | `state`: `reminder`, `missing`, `missing_alert`, `settling`, `warming`, `scale_error`. |
| Set the empty base / add a known weight | `scale_state`: `need_tare`, `need_cal`, `fault`, `no_data`, `ready`. |
| Today’s millilitres and last sip | `today_ml`, `last_drink_ml`, plus drink events saved on the phone. |
| Next reminder | `next_check_sec`. |

`presence_enabled` is read-only. The app does not send it.

Code for framing and validation lives in `lib/protocol/bottle_protocol.dart` (same rules as the Mac app). Connection behaviour is in `lib/ble/`. The words on screen and the goal / history math are in `lib/logic/hydration.dart`.

## Firmware proposals

These would need firmware changes. They are not implemented here.

1. A status field for why reminders are quiet (`night`, `clock`, `phone_away`) so the app does not infer night mode from `active == false`.
2. Battery level, if the hardware can measure it. The settings screen in the design asks for it.
3. Water temperature, if a sensor is added.
4. A snooze command (for example 30 minutes) that pauses the beep without changing the daily window.
5. A tested way for the bottle to keep alerting when the phone app is suspended, or an explicit statement that phone notifications are the only background reminder.

## Tests

```bash
flutter test
```

Covers JSON framing and reassembly, settings and Wi-Fi checks, secret redaction, the home status sentences, the daily goal, reminder times, history grouping and CSV, and connect / reject / reconnect with a fake radio.
