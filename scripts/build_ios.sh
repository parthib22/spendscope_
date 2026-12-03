#!/usr/bin/env bash
# macOS only (needs Xcode). Produces an UNSIGNED .ipa in dist/ that you can sign/sideload yourself
# (AltStore, Sideloadly, ...) or open in Xcode to sign with your Apple ID / developer account.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(uname)" = "Darwin" ] || { echo "iOS builds need macOS + Xcode. Use the GitHub Actions workflow instead (see README)."; exit 1; }

bash scripts/prepare_platforms.sh
flutter pub get
[ "${SKIP_TESTS:-0}" = "1" ] || flutter test

VER="$(grep -E '^version:' pubspec.yaml | sed -E 's/version:[[:space:]]*//; s/\+.*//')"
flutter build ios --release --no-codesign --split-debug-info=build/symbols

rm -rf dist/Payload && mkdir -p dist/Payload
cp -R build/ios/iphoneos/Runner.app dist/Payload/
( cd dist && zip -qry "SpendScope-$VER-unsigned.ipa" Payload && rm -rf Payload )
echo; echo "Done: dist/SpendScope-$VER-unsigned.ipa"
