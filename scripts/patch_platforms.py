#!/usr/bin/env python3
"""Idempotent fix-ups applied to the platform folders that `flutter create` generates.

 * Android: INTERNET permission (release builds don't get it by default - without it the
   Gemini calls fail), and the launcher name "SpendScope".
 * iOS: the home-screen name "SpendScope".
 * removes the stock widget_test.dart (it references a MyApp class that doesn't exist here).
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent

# ---- Android manifest -------------------------------------------------------------------
manifest = root / "android/app/src/main/AndroidManifest.xml"
if manifest.exists():
    s = manifest.read_text(encoding="utf-8")
    if "android.permission.INTERNET" not in s:
        s = s.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="SpendScope"', s, count=1)
    manifest.write_text(s, encoding="utf-8")
    print("patched", manifest.relative_to(root))
else:
    print("note: no Android manifest found (skipping)")

# ---- iOS Info.plist ---------------------------------------------------------------------
plist = root / "ios/Runner/Info.plist"
if plist.exists():
    s = plist.read_text(encoding="utf-8")
    for key in ("CFBundleDisplayName", "CFBundleName"):
        s = re.sub(r"(<key>%s</key>\s*<string>)[^<]*(</string>)" % key, r"\1SpendScope\2", s)
    plist.write_text(s, encoding="utf-8")
    print("patched", plist.relative_to(root))

# ---- stock test -------------------------------------------------------------------------
wt = root / "test/widget_test.dart"
if wt.exists() and "MyApp" in wt.read_text(encoding="utf-8"):
    wt.unlink()
    print("removed stock test/widget_test.dart")
sys.exit(0)
