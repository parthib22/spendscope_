#!/usr/bin/env bash
# Generates the android/ and ios/ folders (they are not stored in git) and applies our fix-ups.
# Safe to run any number of times.
set -euo pipefail
cd "$(dirname "$0")/.."

command -v flutter >/dev/null 2>&1 || { echo "Flutter was not found on PATH. Install it from https://docs.flutter.dev/get-started/install"; exit 1; }

# `flutter create .` must never touch our own sources: back them up and put them back.
BK="$(mktemp -d)"
cp pubspec.yaml analysis_options.yaml README.md "$BK"/ 2>/dev/null || true
cp -R lib "$BK/lib"
[ -d test ] && cp -R test "$BK/test"

flutter create --platforms=android,ios --org app.spendscope --project-name spendscope --no-pub . >/dev/null

cp "$BK/pubspec.yaml" "$BK/analysis_options.yaml" . 
[ -f "$BK/README.md" ] && cp "$BK/README.md" README.md
cp -R "$BK/lib/." lib/
[ -d "$BK/test" ] && cp -R "$BK/test/." test/
rm -rf "$BK"

python3 scripts/patch_platforms.py

# App icon (from app-icon.png + assets/icon/icon-foreground.png) for Android and iOS
flutter pub get >/dev/null
dart run flutter_launcher_icons || echo "WARNING: could not generate launcher icons (the app will use the default Flutter icon)."
echo "Platform folders ready."
