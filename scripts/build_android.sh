#!/usr/bin/env bash
# One command -> signed-with-debug-key (or your own key) APKs in dist/:
#   per-architecture: arm64-v8a (almost every phone), armeabi-v7a (old 32-bit), x86_64 (emulators/Chromebooks)
#   plus one universal APK that runs everywhere.
# Optional:  SKIP_TESTS=1   skip unit tests      BUILD_AAB=1   also build a Play Store bundle
set -euo pipefail
cd "$(dirname "$0")/.."

bash scripts/prepare_platforms.sh
flutter pub get
[ "${SKIP_TESTS:-0}" = "1" ] || flutter test
if [ -f android/key.properties ]; then python3 scripts/enable_release_signing.py; fi

VER="$(grep -E '^version:' pubspec.yaml | sed -E 's/version:[[:space:]]*//; s/\+.*//')"
OUT=build/app/outputs/flutter-apk
rm -rf dist && mkdir -p dist

flutter build apk --release --split-per-abi --split-debug-info=build/symbols
for abi in arm64-v8a armeabi-v7a x86_64; do
  cp "$OUT/app-$abi-release.apk" "dist/SpendScope-$VER-$abi.apk"
done

flutter build apk --release --split-debug-info=build/symbols
cp "$OUT/app-release.apk" "dist/SpendScope-$VER-universal.apk"

if [ "${BUILD_AAB:-0}" = "1" ]; then
  flutter build appbundle --release --split-debug-info=build/symbols
  cp build/app/outputs/bundle/release/app-release.aab "dist/SpendScope-$VER.aab"
fi

echo; echo "Done. Files in dist/:"; ls -lh dist
