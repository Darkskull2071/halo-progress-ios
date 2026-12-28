# Halo Progress for iPhone

**Version 0.1.0** · A native iPhone app that pairs with a Halo Ring 4 over Bluetooth and syncs its readings into calm daily rings, trends, and history.

> **Status:** Source code is ready for a Mac and Xcode. It is not yet on the App Store. The Bluetooth connection is **unofficial** and has **not yet been tested on a real Halo Ring 4**. See [Limits](#limits) before you rely on it.

This is a new app. It does not replace the web app in the `halo-progress` repo. iPhone Safari cannot use Bluetooth for a web app, so ring sync needs a native app.

## What it does

- Scans for and pairs with rings that use the **LuckRing** app's Bluetooth service (`F618`, write `B002`, notify `B001`).
- Sends the startup bundle (profile, clock, goals, logging switch) and asks the ring to record heart rate and blood oxygen between syncs.
- Reads stored history from the ring, then builds one set of daily values:
  - Sleep and deep sleep from the sleep timeline.
  - Steps from activity buckets.
  - Resting heart rate from the lower part of the day's heart-rate range.
  - Average HRV, blood oxygen, skin temperature, and stress.
- Keeps everything in local storage on the iPhone. No account, server, ads, or tracking.
- Shows three daily rings (Sleep, Steps, Recovery), 7-day check-ins, recovery signs, and vitals.
- Shows 7-day and 30-day charts on the Trends tab.
- Shows grouped days and an edit/add sheet on the History tab.
- Has a "Check heart rate" action and a "Find ring" action.
- Includes sample data for trying the app without a ring and for App Store screenshots. Sample data never replaces your saved logs.

## Limits

- **Not supported by Halo or Coolwear.** The Bluetooth commands come from public reverse-engineering notes. A ring firmware or app update can break them.
- **Not tested on a Halo Ring 4 yet.** The notes were proven on a similar ring that uses the LuckRing app (TK18 / Coolwear K6 family). Your Halo Ring 4 may work, may partly work, or may not answer at all. Pair your ring in the LuckRing app first, then test this app.
- **Sync needs the app open.** Background Bluetooth sync is not enabled. The app connects and syncs on launch when it has a saved ring, when it returns to the foreground, and when you tap **Sync now**.
- **Estimates only.** Ring values are wellness estimates. This is not a medical device and it does not diagnose, treat, or prevent any condition.
- **No Apple Health support in 0.1.0.** Data stays in the app unless you export a backup file.

## Run on your Mac

Requirements:

- A Mac with **Xcode 16 or newer** (iOS 17 or later deployment target). Use the current Xcode, such as Xcode 26, for App Store uploads.
- An iPhone with iOS 17 or later, and a USB cable for the first install.
- [Homebrew](https://brew.sh) and XcodeGen:

```bash
brew install xcodegen
```

Steps:

```bash
git clone https://github.com/Darkskull2071/halo-progress-ios.git
cd halo-progress-ios
./scripts/bootstrap.sh
open HaloProgress.xcodeproj
```

In Xcode:

1. Select the **HaloProgress** project target, then **Signing & Capabilities**.
2. Turn on **Automatically manage signing** and choose your Team.
3. Change the **Bundle Identifier** to your own unique ID, such as `com.yourname.haloprogress`. If you also change `project.yml`, keep both in sync; XcodeGen overwrites the Xcode project each time it runs.
4. Connect your iPhone by cable. Trust the computer. On the iPhone, turn on **Developer Mode** under **Settings → Privacy & Security → Developer Mode** if iOS asks.
5. Choose your iPhone as the run destination and press **Run** (⌘R).
6. If iOS blocks the first launch, open **Settings → General → VPN & Device Management** on the iPhone and trust your developer certificate.

On first launch, tap **Get started**, finish setup, then tap **Connect your ring**. Allow Bluetooth when iOS asks. Keep the ring near the iPhone and awake.

For App Store and TestFlight, follow [docs/RELEASE.md](docs/RELEASE.md).

## Build check

Every push that changes the app or `project.yml` runs [`.github/workflows/ios-build.yml`](.github/workflows/ios-build.yml):

- Runner: `macos-26-intel` with Xcode 26. The build also checks that `PrivacyInfo.xcprivacy` is inside the app bundle.
- Installs XcodeGen, generates `HaloProgress.xcodeproj`, and builds the app for the iOS Simulator with `CODE_SIGNING_ALLOWED=NO`.
- Runs the unit tests on an iPhone Simulator. The tests check 20-byte packet framing, frame reassembly, the startup bundle, live heart-rate opcode 24, record decoding, sleep timelines, daily summaries, progress math, sample-data safety, and backup export.

The build check and tests prove that the code compiles and the logic passes. They cannot test Bluetooth or a real ring.

The privacy and support pages in `docs/` publish to GitHub Pages through [`.github/workflows/docs.yml`](.github/workflows/docs.yml):

- Privacy: https://darkskull2071.github.io/halo-progress-ios/privacy.html
- Support: https://darkskull2071.github.io/halo-progress-ios/support.html

## How the ring sync works

1. **Scan:** CoreBluetooth scans for nearby devices. Devices that advertise service `F618`, the `0xFF64` manufacturer ID, or ring-like names are marked **Likely ring**.
2. **Connect:** The app connects, finds the `F618` service, turns on notifications on `B001`, and keeps `B002` for writes.
3. **Handshake:** The app sends the startup TLV bundle (user info, clock, language, data switch, goals, pair flag), the auto-monitoring config, and requests firmware and battery.
4. **History:** The app requests steps, sleep, heart rate, blood oxygen, HRV, temperature, and stress one type at a time. The ring streams frames back. The app acknowledges each frame so the ring can move on, and decodes it.
5. **Summarise:** Records are keyed by their time stamp so a replay never double-counts. The app turns them into per-day values and merges them into the local log for each day.
6. **Live heart rate:** **Check heart rate** turns on the real-time stream, takes the first valid reading, then turns it off.

There is no destructive "clear ring data" command. Syncing is safe to repeat.

## Project structure

```text
.github/workflows/ios-build.yml   Mac build check (XcodeGen + xcodebuild)
.github/workflows/docs.yml        Publishes docs/ to GitHub Pages
HaloProgress/
  HaloProgressApp.swift           App entry, TabView, foreground hook
  AppModel.swift                  Local store, settings, ring bridge, backup
  Models.swift                    Daily logs, settings, progress, demo data
  RingProtocol.swift              Packet framing, TLV, UUIDs (adapted, see credit)
  RingCodec.swift                 Startup bundle and record decoders (adapted)
  RingBLEManager.swift            CoreBluetooth, sync pager, day summaries
  Theme.swift                     Palette, rings, cards, button styles
  Components.swift                Stepper rows, banners, share sheet
  OnboardingView.swift            Welcome, goals, profile
  TodayView.swift                 Rings, week strip, recovery, vitals, insight
  TrendsView.swift                7/30-day charts and goal rhythm
  HistoryView.swift               Grouped days and summary
  LogEditorView.swift             Manual add/edit and delete
  PairingView.swift               Scan and connect screen
  SettingsView.swift              Ring, goals, profile, logging, data, links
  PrivacyInfo.xcprivacy           Privacy manifest (UserDefaults reason CA92.1)
  Assets.xcassets/                App icon (1024, no alpha) and accent colour
HaloProgressTests/
  RingProtocolTests.swift         Packet framing, encoder, decoder, sleep pages
  RingAccumulatorTests.swift      Per-day steps, sleep, vitals, replay safety
  ProgressMathTests.swift         Rings, recovery score, streaks, sanitizers
project.yml                       XcodeGen project definition
scripts/bootstrap.sh              Generates the Xcode project on a Mac
docs/                             Privacy, support, App Store text, release steps
```

## Privacy

- Logs and settings are stored in `UserDefaults` on the device.
- `HaloProgress/PrivacyInfo.xcprivacy` declares no tracking, no collected data, and only the UserDefaults required-reason API (`CA92.1`).
- Profile values (age, sex, height, weight) are sent only to the ring over Bluetooth.
- Backup files are plain JSON. They stay where you save or share them.
- The app makes no network calls for your data. The only network use is opening the privacy or support links in Safari.
- See [docs/privacy.html](docs/privacy.html) for the full policy.

## Credit and license

Protocol work is adapted from [PulseLoopiOS](https://github.com/saksham2001/PulseLoopiOS), licensed under CC BY 4.0. See [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md) for the changes and attribution.

Halo, Halo Ring, and LuckRing belong to their owners. Halo Progress is an independent project and is not affiliated with them.

## Version

Current version: **0.1.0** · See [CHANGELOG.md](CHANGELOG.md) and [docs/APP_STORE.md](docs/APP_STORE.md).
