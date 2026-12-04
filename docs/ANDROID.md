# Android build guide

## Quick start

* **Windows:** double-click `build.bat`.
* **macOS / Linux:** `bash scripts/build_android.sh`
* **GitHub:** Actions → *Android* (or *Build all*) → Run workflow → download the `SpendScope-android` artifact.

Output goes to `dist/`.

## Which APK do I install?

| File | Phones | Notes |
|---|---|---|
| `…-arm64-v8a.apk` | Practically every phone made since ~2017 | **The one to use** |
| `…-armeabi-v7a.apk` | Old 32-bit ARM phones | Only if arm64 refuses to install |
| `…-x86_64.apk` | Android emulators, some Chromebooks / tablets | Not for normal phones |
| `…-universal.apk` | Everything | Contains all of the above, so it is the biggest |

Not sure? Install the universal one, or check your phone's architecture in a "device info" app.

## Installing

1. Copy the APK to the phone (USB, Drive, messaging app).
2. Open it; Android will ask you to allow installs from that source ("Install unknown apps").
3. Install. Updating later: install a newer APK signed with the **same key** (see below), otherwise Android
   asks you to uninstall first.

## Signing

By default the build signs with Flutter's **debug key**. That is fine for sideloading and testing but:

* APKs built on different computers use different debug keys, so they cannot update each other.
* Google Play does not accept debug-signed apps.

To use your own key:

```bash
keytool -genkey -v -keystore android/app/upload-keystore.jks -storetype JKS \
        -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties` (never commit it, it is in `.gitignore`):

```
storePassword=YOUR_PASSWORD
keyPassword=YOUR_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

Then build again. `scripts/build_android.sh` applies the signing config automatically
(`scripts/enable_release_signing.py`, needs Python 3). `build.bat` does the same if Python is
installed. **Back up the keystore file and passwords**: losing them means you can never update the app.

If the automatic patch reports that it could not recognise your `build.gradle(.kts)`, add the standard
signing block from the [Flutter docs](https://docs.flutter.dev/deployment/android#sign-the-app) by hand.

### Signing in GitHub Actions

Add these repository secrets and the workflow signs for you:
`ANDROID_KEYSTORE_BASE64` (`base64 -w0 upload-keystore.jks`), `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

## Google Play bundle

```bash
BUILD_AAB=1 bash scripts/build_android.sh        # Windows: set BUILD_AAB=1  then run build.bat
```

Produces `dist/SpendScope-<version>.aab`. Play requires your own signing key (above). Google then
generates the right per-architecture APK for each user, so users download only what they need.

## Why is the app small now?

* Flutter **release** builds are optimised and tree-shaken; the old build was a Rust **debug** build.
* One APK per CPU architecture instead of bundling every architecture into one file.
* `--split-debug-info` removes debug symbols from the binary (they are kept in `build/symbols`).

## Troubleshooting

| Problem | Fix |
|---|---|
| Gemini says "Network error" only on release builds | The INTERNET permission is missing. Run `scripts/prepare_platforms.*` again; it adds it. |
| `build.bat` closes immediately | Right-click → *Run as administrator*. |
| "Building with plugins requires symlink support" | Enable Windows *Developer Mode*, or run `build.bat` as administrator. |
| Tests fail and block the build | Set `SKIP_TESTS=1` and rerun (and please report the failure). |
| Gradle/SDK licence errors | Run `flutter doctor --android-licenses` and accept all. |
