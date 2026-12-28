# App Store listing text

Use this text in App Store Connect for version **0.1.0**. Check every field against App Store Connect limits before you submit.

## App information

| Field | Value |
|---|---|
| App name | Halo Progress |
| Subtitle (30 max) | Ring sync & daily rings |
| Bundle ID | `com.darkskull2071.haloprogress` (change it to your own ID) |
| SKU | `halo-progress-ios-001` |
| Primary category | Health & Fitness |
| Secondary category | Lifestyle (optional) |
| Price | Free |
| In-app purchases | None |
| Age rating | Answer the questionnaire. Likely 12+ because of health information. |
| Copyright | 2026 Darkskull2071 |
| Support URL | https://darkskull2071.github.io/halo-progress-ios/support.html |
| Privacy Policy URL | https://darkskull2071.github.io/halo-progress-ios/privacy.html |
| Marketing URL | https://darkskull2071.github.io/halo-progress-ios/ |
| Version | 0.1.0 |
| Build | 1 |

## Promotional text (170 max)

> Pair your Halo ring. Sync sleep, steps, heart rate, HRV, and more. Your readings stay private on your iPhone.

## Description (4000 max)

Halo Progress is a calm, private tracker for your Halo Ring 4. It connects to your ring with Bluetooth and brings your readings into one simple place on your iPhone.

No account. No ads. No tracking. Your data stays on your iPhone.

**SYNC YOUR RING**

Pair your ring in the app, then let it sync. Halo Progress reads stored history from rings that use the LuckRing app's Bluetooth service. It asks the ring for steps, sleep, heart rate, HRV, blood oxygen, skin temperature, and stress, then sums each day for you.

You can also check your heart rate on demand and ask your ring to buzz if it gets lost under a cushion.

**YOUR DAILY RINGS**

Three rings show how your day is going:
- Sleep, compared with your sleep goal.
- Steps, compared with your step goal.
- Recovery, a simple estimate based on HRV, resting heart rate, and sleep.

**TRENDS AND HISTORY**

Look at 7-day and 30-day charts for sleep, steps, resting heart rate, and HRV. See which days you reached your goals. Open any day in History to read it again, add a note, or correct a value by hand.

**PRIVATE BY DESIGN**

Your logs and settings stay in the app on your iPhone. There is no account and no server. Export a backup file whenever you want.

**IMPORTANT TO KNOW**

- Halo Progress is an independent project. It is not affiliated with, sponsored by, or endorsed by Halo or Coolwear, the maker of the LuckRing app.
- The Bluetooth connection is unofficial. It may not work with every Halo Ring 4 unit or firmware version. Pair your ring in the LuckRing app first.
- Sync happens when the app opens, when it returns to the foreground, and when you tap Sync now. The app does not sync while it is closed.
- Apple Health sync is not included in this version.
- Halo Progress gives wellness estimates only. It is not a medical device and does not diagnose, treat, or prevent any condition. Always talk to a health professional about your health.

## Keywords (100 max, comma separated)

halo ring,smart ring,sleep tracker,steps,hrv,heart rate,recovery,bluetooth

## What's New in 0.1.0

First release. Pair a Halo Ring 4, sync stored readings, see daily rings, trends, and history, and keep everything private on your iPhone.

## App Privacy answers (App Store Connect)

- **Data linked to you:** None.
- **Data used to track you:** None.
- **Data not linked to you:** None collected by the developer. Health and fitness data stays on the device and is not sent to the developer.
- **Third-party advertising:** No.
- **Third-party analytics:** No.

Explain in the privacy notes: all logs, goals, and profile values are stored locally on the device; profile values are sent only to the paired ring over Bluetooth; backup files are created only when the user exports one.

## App Review information

Add this to **Review Notes**:

> Halo Progress pairs with a Halo Ring 4 over Bluetooth. No account or login is needed.
>
> To test without a physical ring: on the first screen tap "Explore with demo data", or open Settings and tap "Show sample data". Today, Trends, History, and Settings then show example readings. Sample data is read-only. Tap "Hide sample data" to return to your own logs.
>
> To test with a ring: open Settings, tap "Connect your ring", allow Bluetooth, keep the ring awake and nearby, and pick the ring in the scan list. Wait 30 to 60 seconds for the first sync. The ring should already be paired in the LuckRing app. "Check heart rate" tests a live reading.
>
> Bluetooth uses an unofficial connection for the LuckRing app's service. Halo Progress is independent and is not made by Halo or Coolwear.
>
> All user data stays in the app on the device. Privacy policy: https://darkskull2071.github.io/halo-progress-ios/privacy.html
>
> Contact: https://github.com/Darkskull2071/halo-progress-ios/issues

If the reviewer cannot test the ring and asks for a demo video, record: onboarding, demo data, Settings → Connect your ring, a sync, Trends, History, and export backup.

## Export compliance

- The app uses only standard HTTPS and Bluetooth. It does not use encryption that needs an export declaration.
- `ITSAppUsesNonExemptEncryption` is set to `false` in the generated Info.plist.

## Screenshots

Capture on the newest 6.9-inch iPhone (or the required size shown in App Store Connect). Use the real app, light mode.

Suggested set and captions:

1. Today screen with demo data and rings. Caption: "Your ring. Your progress."
2. Settings ring card with a connected ring, or Pairing screen. Caption: "Pair once. Sync fast."
3. Trends screen with Sleep chart. Caption: "See your patterns."
4. History screen with rows. Caption: "Every day, in one place."
5. Settings screen showing goals and profile. Caption: "Tune it to you."

Do not show real health data from a real person in public screenshots. Use demo data.

## App icon

- File: `HaloProgress/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`
- 1024 × 1024 PNG, sRGB, no alpha channel.
- Design: three gold, peach, and sage rings on a deep forest background, matching the Halo Progress web app.

## Trademark and naming risk

"Halo" is also used by other products, including Amazon's discontinued Halo (not this ring). Halo Ring 4 and LuckRing are owned by their companies. The listing must clearly say the app is independent. If App Review objects to the name, be ready to rename the app (for example "Ring Progress") and keep the description honest about compatibility.
