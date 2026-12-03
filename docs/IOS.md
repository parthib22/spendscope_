# iOS build guide

Apple only allows iOS apps to be compiled on a Mac with Xcode. You have three options:

## Option A: GitHub Actions (no Mac needed)

1. Push this project to a GitHub repository.
2. **Actions → "iOS" (or "Build all") → Run workflow.**
3. Download the `SpendScope-ios` artifact: `SpendScope-<version>-unsigned.ipa`.

GitHub provides the macOS machine. Public repositories are free; private ones use your included minutes
(macOS minutes count extra).

## Option B: your own Mac

```bash
bash scripts/build_ios.sh
```

Needs Xcode (from the App Store) and Flutter. Output: `dist/SpendScope-<version>-unsigned.ipa`.
To run on a connected iPhone straight from source instead: open `ios/Runner.xcworkspace` in Xcode,
pick your team under *Signing & Capabilities*, and press Run (or `flutter run`).

## Option C: an Apple-signed build (TestFlight / App Store)

Requires a paid Apple Developer account ($99/year). Open `ios/Runner.xcworkspace` in Xcode, set your
team and a unique bundle identifier, then *Product → Archive → Distribute App*.

## Installing the unsigned IPA

The `.ipa` from Options A/B is **not signed**, so iOS will not run it as-is. Sign it with your own Apple ID using
one of these (follow each tool's own instructions):

* **Sideloadly** (Windows/macOS) or **AltStore**: install the IPA using a free Apple ID.
  Free-account apps expire after **7 days** and must be re-signed; a paid developer account lasts a year.
* Re-sign it in your own CI with your certificate and provisioning profile.

Nothing in this app needs special iOS entitlements or permissions: the file picker and network access work
without any extra Info.plist entries.

## Known limits

* The iOS UI uses the system font (San Francisco) for body text, like the original web UI did; Instrument
  Serif is bundled for headings.
* This project has been written so that it builds for iOS, but it has not been run on an iOS device by the
  author of this port. If something looks off, please report it.
