# Release steps for iPhone and the App Store

This guide is for a Mac with Xcode. Follow it in order. Steps 1 to 7 put the app on your own iPhone. Steps 8 to 13 send it to TestFlight and the App Store.

## 1. Install the tools

1. Install **Xcode 26 or newer** from the Mac App Store. Open it once and let it install its extra components.
2. Install Homebrew if you do not have it: https://brew.sh
3. Install XcodeGen:

```bash
brew install xcodegen
```

4. Sign in to Xcode with your Apple ID: **Xcode → Settings → Accounts**.

## 2. Get the code

```bash
git clone https://github.com/Darkskull2071/halo-progress-ios.git
cd halo-progress-ios
./scripts/bootstrap.sh
open HaloProgress.xcodeproj
```

`bootstrap.sh` runs `xcodegen generate`. Run it again after you edit `project.yml` or add source files.

## 3. Set your signing identity

1. In Xcode, select the project **HaloProgress** in the left sidebar, then the target **HaloProgress**.
2. Open **Signing & Capabilities**.
3. Tick **Automatically manage signing**.
4. Choose your **Team**.
5. Change **Bundle Identifier** to an ID only you control, for example `com.yourname.haloprogress`.
6. If you want to keep this ID when you regenerate the project, change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` too. The two must match.

A free Apple ID can install the app on your own iPhone for a short trial period. An **Apple Developer Program** membership (about $99 a year) is needed for TestFlight and the App Store.

## 4. Install on your iPhone

1. Connect the iPhone to the Mac with a USB cable. Tap **Trust** on the iPhone.
2. If iOS asks, turn on **Developer Mode**: iPhone **Settings → Privacy & Security → Developer Mode**, then restart the iPhone.
3. In Xcode, choose your iPhone in the run destination menu at the top.
4. Press **Run** (⌘R). Xcode builds, signs, installs, and opens the app.
5. If the iPhone blocks the app, open **Settings → General → VPN & Device Management** and trust your developer certificate.
6. On first launch, allow **Bluetooth**.

## 5. Test with your ring

1. Open the **LuckRing** app first and confirm the ring connects there. Close or leave it in the background.
2. In Halo Progress, finish setup, then open **Settings → Connect your ring**.
3. Keep the ring awake and close to the iPhone. Tap your ring in the list when it appears.
4. Allow 30 to 60 seconds for the first sync. Watch the sync stage text in Settings.
5. Check:
   - Battery and firmware show up in the ring card.
   - Today shows sleep, steps, and recovery after the sync.
   - **Check heart rate** returns a live reading.
   - **Find ring** makes the ring buzz (if supported).
   - Days appear in **History**, and charts appear in **Trends**.
6. If a value is wrong, use **Today → Edit today's log** or open the day in History. Use **Export backup** to keep a copy.

What to report back if something fails:

- The ring's name as shown in the scan list.
- The sync stage where it stops.
- Whether battery and firmware show up.
- Any red error message.
- A description of what your phone shows.

## 6. Run the build check again

Push your changes to `main` (or open a pull request). GitHub Actions runs **Build iOS app** on `macos-26-intel` with Xcode 26. It builds the app, checks that the privacy manifest is bundled, and runs the unit tests on an iPhone Simulator. A green check means the Swift code compiles and the protocol, progress, and sample-data tests pass. It does not test Bluetooth or a real ring.

## 7. Check the docs pages

The `Publish privacy and support pages` workflow deploys `docs/` to GitHub Pages. Open both links on your iPhone and make sure they load:

- https://darkskull2071.github.io/halo-progress-ios/privacy.html
- https://darkskull2071.github.io/halo-progress-ios/support.html

If Pages is not on yet, open the repo **Settings → Pages** and set **Source** to **GitHub Actions**, then run the workflow again.

## 8. Join the Apple Developer Program

1. Go to https://developer.apple.com/programs/ and enrol (about $99 a year).
2. In https://appstoreconnect.apple.com, accept the latest agreements under **Business**.
3. Wait until your account shows **Active** and you can create apps.

## 9. Create the App Store Connect record

1. In App Store Connect, open **Apps → + → New App**.
2. Platform: **iOS**.
3. Name: **Halo Progress** (if taken, use a name like "Halo Progress: Ring Sync" or "Ring Progress").
4. Primary language: English (U.S.).
5. Bundle ID: pick the same ID you set in Xcode.
6. SKU: `halo-progress-ios-001`.
7. User access: full access.
8. Fill the listing using [APP_STORE.md](APP_STORE.md), including the privacy policy URL and support URL.

## 10. Archive and upload

1. In Xcode, set the run destination to **Any iOS Device (arm64)**.
2. Check the version: **Marketing Version 0.1.0**, **Build 1**.
3. Choose **Product → Archive**.
4. When Organizer opens, select the archive and click **Distribute App**.
5. Choose **App Store Connect → Upload**, keep the defaults, and upload.
6. Wait for processing in App Store Connect (usually 5 to 30 minutes).
7. If App Store Connect asks for encryption information, answer that the app uses only standard HTTPS/Bluetooth and is exempt (the Info.plist already sets `ITSAppUsesNonExemptEncryption` to false).

## 11. TestFlight

1. In App Store Connect, open your app → **TestFlight**.
2. Add yourself under **Internal Testing**.
3. Install **TestFlight** from the App Store on your iPhone and accept the invite.
4. Install Halo Progress from TestFlight. Test the ring again.
5. For external testers, submit the build to **Beta App Review** and add a short description.

## 12. App Privacy, age rating, and review

1. **App Privacy:** answer that the app does not collect data. It stores data locally on the device only. See APP_STORE.md.
2. **Age Rating:** complete the questionnaire honestly. Expect 12+ because the app shows health information.
3. **Screenshots:** upload the required iPhone size. Use demo data, not real health data.
4. **App Review Information:** paste the review notes from APP_STORE.md and include a contact who can answer questions.
5. Submit for review with **Version 0.1.0**.

Common review concerns and honest answers:

- **Why does it need Bluetooth?** To pair with the user's ring and read its stored history.
- **Is it an official Halo app?** No. It is independent. This is stated in the listing, the app, the privacy policy, and the review notes.
- **Medical claims?** The app calls all readings wellness estimates and says it is not a medical device.
- **Account deletion?** There are no accounts.
- **Demo for reviewers:** Sample data is available on the first screen and in Settings.
- **Trademark:** If Apple objects to the name "Halo", rename the app and icon text, keep the "independent" note, and resubmit.

## 13. Release and update

1. After approval, release manually or set automatic release.
2. To ship an update:
   - Update `MARKETING_VERSION` and `CFBundleShortVersionString` in `project.yml` (both should match).
   - Increase `CURRENT_PROJECT_VERSION` / `CFBundleVersion` by 1 for every upload.
   - Update CHANGELOG.md and the listing text.
   - Commit, tag, and push.
   - Archive and upload again; attach the new build in App Store Connect.

## On-device troubleshooting

| Symptom | What to try |
|---|---|
| No ring in the scan list | Open LuckRing, connect there once, close it, then scan again. Keep the ring awake. |
| "This device does not offer the LuckRing ring service" | You picked another nearby device, or the ring is a model that does not use the LuckRing service. |
| Sync stops at one stage | Some rings do not store that data type. The app skips it after 6 seconds. Watch if later stages finish. |
| Battery or firmware empty | The ring did not answer those requests. Reconnect and sync again. |
| No sleep or steps | Keep the ring nearby during the full sync. Check ring logging settings in Settings. |
| Bluetooth permission was denied | iPhone Settings → Privacy & Security → Bluetooth → turn on Halo Progress. |
| App installs but will not open | Trust your developer certificate under Settings → General → VPN & Device Management. |

## Do not commit

- `HaloProgress.xcodeproj/` (generated by XcodeGen)
- `HaloProgress/Info.plist` (generated by XcodeGen)
- Signing certificates, provisioning profiles, API keys, or Apple ID passwords
- Real health data or backup files
