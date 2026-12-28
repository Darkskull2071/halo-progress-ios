# Changelog

## 0.1.0 - 2026-12-28

First native iPhone version of Halo Progress.

### Added

- SwiftUI app for iPhone, iOS 17 or later.
- Bluetooth pairing screen for Halo Ring 4 rings that use the LuckRing app service.
- Automatic startup handshake, ring clock sync, profile sync, step goal sync, and ring logging settings.
- Stored history sync for steps, sleep, heart rate, HRV, blood oxygen, temperature, and stress.
- Auto-reconnect while the app is open, and reconnect/sync when the app returns to the foreground.
- Today screen with three daily rings (Sleep, Steps, Recovery), week check-ins, recovery signs, and vitals.
- Trends screen with 7-day and 30-day charts for sleep, steps, resting heart rate, and HRV.
- History list with grouped days and a manual log editor.
- Settings screen with ring controls, goals, profile, backup export, sample data, and privacy links.
- Live "Check heart rate" action and "Find ring" action.
- Privacy manifest that declares UserDefaults access (`CA92.1`), no tracking, and no collected data.
- Privacy policy and support pages on GitHub Pages.
- GitHub Actions build check on `macos-26-intel` with Xcode 26, plus unit tests for the ring protocol, daily summaries, progress math, sample-data safety, and backup export.
- App Store listing text and release steps.

### Fixed

- "Check heart rate" now sends the live heart-rate toggle opcode (24). Opcode 7 is only the incoming stream from the ring.
- Sample data is a read-only overlay. Showing it no longer erases saved logs. Edit, delete, and Clear all logs are blocked while sample data is shown, and backup export still uses real logs.
- Manual Disconnect now stays disconnected until you tap Reconnect, Connect your ring, or reopen the app.
- A partial sync now saves the readings that arrived before a disconnect or Bluetooth loss.
- Writes prefer acknowledged writes when the ring offers them, and fall back to write-without-response when that is the only option.
- Sleep segments use the full gap between sleep events, matching the reference decoder.
- Bluetooth turning off and on again now reconnects to a saved ring automatically.
- Starting a scan for a new ring cancels a pending auto-reconnect to the old ring.
- Blood pressure is no longer requested during sync because the app does not show or store it.

### Known limits

- The Bluetooth connection is unofficial and is not supported by Halo or Coolwear.
- Continuous background sync is not enabled. The app syncs when it connects, when it opens or returns to the foreground, and when you tap Sync now.
- Ring readings are wellness estimates, not medical measurements.
- Apple Health read/write is not part of this version.
