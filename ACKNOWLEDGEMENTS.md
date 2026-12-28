# Acknowledgements

## PulseLoopiOS

The Bluetooth protocol work in `HaloProgress/RingProtocol.swift`, `HaloProgress/RingCodec.swift`, and parts of `HaloProgress/RingBLEManager.swift` is adapted from [PulseLoopiOS](https://github.com/saksham2001/PulseLoopiOS).

- Copyright: Saksham Bhutani and PulseLoopiOS contributors.
- License: [Creative Commons Attribution 4.0 International (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/).
- Changes for Halo Progress:
  - Removed the other ring families and the general driver layer.
  - Renamed and trimmed the protocol code for one ring family.
  - Kept the 20-byte packet framing, startup bundle, history pager, and record layouts.
  - Added value range checks, per-day summaries, and a new SwiftUI app.
  - Wrote a simpler Bluetooth manager with auto-reconnect and a daily aggregate builder.

PulseLoopiOS says its LuckRing / TK18 protocol notes came from reverse-engineering the LuckRing app and vendor SDK. That protocol is unofficial. Halo and Coolwear do not support it or approve it. It may not work with every Halo Ring 4 unit, app version, or firmware version.

## App name and icon

The Halo Progress name, calm cream and forest look, and app icon come from the Halo Progress web app in the `halo-progress` repository.

## Trademarks

Halo, Halo Ring, and LuckRing are names of their owners. Halo Progress is an independent project. It is not affiliated with, sponsored by, or endorsed by Halo or Coolwear.
