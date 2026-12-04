# SpendScope (Flutter)

Drop in a CSV of your expenses and see your month clearly: totals, categories, day-by-day and
hour-by-hour patterns, a "play your month" story, and optional **Gemini** AI insights and chat.

This is a Flutter rewrite of the original Tauri + Rust app. It has the same screens, the same
analytics and the same Gemini behaviour, and it builds for **Android and iOS** from one codebase.

| Screen | What it does |
|---|---|
| Overview | Total, sparkline, fixed vs flexible spend, category breakdown, day-by-day scrubber, top merchants, biggest purchases, **Play your month** story |
| Insights | Gemini: spender type, habits score, savings ideas, budget, forecast, fun facts, 30-day challenge |
| Patterns | 24-hour spending clock, week × hour heatmap, weekday bars, week-by-week, measured habits |
| Ask | Chat with your own spending data |

Your CSV is analysed **on the device**. Only a compact text summary goes to Gemini, and only when you
ask for AI features. The API key is stored on the device only.

## CSV format

Columns `amount, comment, commit_time` (other common names are detected: `price`, `note`, `date`,
`timestamp`, ...). Dates like `11/1/26, 12:57 AM`, `2026-11-01 12:57`, `01-11-2026 12:57` and plain
dates all work, including the "narrow no-break space" Android/Google exports put before AM/PM. The reader also copes with a BOM, UTF-16 files, `;` or tab separators and `a.m./p.m.`. Unreadable rows are skipped and reported, never fatal; if nothing can be read, the error message says why. `test/fixtures/spends_nov_2026.csv` is a real export used as a regression test. A sample is in
`assets/data/sample.csv` (also available from the app's **Try with sample data** button).

## Look and feel

The UI follows the original app's exact metrics (colours, type sizes, spacing, easing). Cards fade and rise as they
scroll into view, numbers count up, and progress bars, charts and the heatmap animate the first time they become
visible. Tabs fade in when you switch to them.

## Build it (one click)

| You are on | Do this | Result |
|---|---|---|
| **Windows** | Double-click **`build.bat`** | Android APKs + a ready-to-build iOS project `.zip` in `dist\` |
| **macOS / Linux** | `bash scripts/build_android.sh` | Android APKs in `dist/` |
| **macOS** | `bash scripts/build_ios.sh` | unsigned `.ipa` in `dist/` |
| **Any OS, no setup** | GitHub → **Actions → "Build all (Android + iOS)" → Run workflow** | APKs + IPA as downloadable artifacts |

`build.bat` installs everything it needs (Java 17, Android command-line tools, Flutter) into
`%LOCALAPPDATA%\SpendScopeTools` the first time, so the first run takes a while. It asks for
administrator rights because Flutter plugins need symlink support on Windows.

iOS can only be compiled on a Mac, which is why the GitHub Actions workflow (it runs on a macOS
machine) is the easiest way to get an iOS build from a Windows PC. Details: [docs/IOS.md](docs/IOS.md).

### What you get

```
dist/
  SpendScope-1.0.0-arm64-v8a.apk     <- install this on almost every phone (2017+)
  SpendScope-1.0.0-armeabi-v7a.apk   <- old 32-bit phones
  SpendScope-1.0.0-x86_64.apk        <- emulators, some Chromebooks
  SpendScope-1.0.0-universal.apk     <- runs everywhere, but larger (contains all of the above)
  SpendScope-1.0.0-unsigned.ipa      <- iOS (from the Mac / GitHub build)
```

Release builds are small: a per-architecture APK is typically in the **low tens of MB**, not hundreds.
The huge size of the old build came from debug builds; this project only builds `--release`.
(Exact sizes depend on the Flutter version; check `dist/`.)

More on Android (signing, Play Store bundle, which APK to pick): [docs/ANDROID.md](docs/ANDROID.md).

## Develop

```bash
bash scripts/prepare_platforms.sh   # once: creates android/ and ios/ (not stored in git)
flutter pub get
flutter run                         # on a connected phone or emulator
flutter test                        # unit tests (analytics, CSV parsing, Gemini helpers)
```

Requirements: Flutter 3.29 or newer (stable channel).

### Project layout

```
lib/
  main.dart                  app entry, theme, routing
  data/                      pure Dart, no Flutter imports (unit-tested)
    analytics.dart             CSV parsing, categorisation, every aggregate   (port of analytics.rs)
    model_ranking.dart         picks the best Gemini model for a key          (port of models.rs)
    gemini_parse.dart          response/schema/error helpers                  (port of gemini.rs)
    gemini.dart                REST client with retries + model fallback      (port of gemini.rs)
  state/app_state.dart       settings, saved data, AI state (ChangeNotifier)
  ui/                        screens, charts (CustomPainter), story mode, settings sheet
assets/                      fonts (Instrument Serif, Inter - both SIL OFL), sample CSV, app icon layers
scripts/                     build and platform-setup scripts
test/                        unit tests
```

`android/` and `ios/` are generated by `flutter create` (the scripts do it for you, add the
INTERNET permission, and set the app name). That keeps the repository small and avoids stale
platform files.

### Notes for people coming from the Rust version

* The categorisation rules, number formats, prompts and JSON schema are unchanged.
* Gemini model handling is unchanged: the model list is ranked, retired models trigger an automatic
  switch, and "Auto" picks the newest Flash model your key can use.
* Saved data (CSV, settings, insights) lives in the platform's key-value store; it is not migrated
  from the old app.
* Haptics use the platform's built-in feedback; drag-and-drop of files (desktop/browser only in the
  old UI) is replaced by the system file picker.

## App icon

The launcher icon is the original three-ring icon (`app-icon.png`; adaptive layers in `assets/icon/`).
`scripts/prepare_platforms.*` generates all Android and iOS sizes with `flutter_launcher_icons`.
To change it, replace `app-icon.png` (1024×1024) and `assets/icon/icon-foreground.png`, then rebuild.

## Licence

Fonts: Instrument Serif and Inter, SIL Open Font License 1.1 (`assets/fonts/OFL-*.txt`).
