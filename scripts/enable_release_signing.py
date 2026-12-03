#!/usr/bin/env python3
"""Make `flutter build apk --release` sign with your own keystore instead of the debug key.

Prerequisite: android/key.properties exists:
    storePassword=...
    keyPassword=...
    keyAlias=upload
    storeFile=upload-keystore.jks      # path relative to android/app/

Works with both the Kotlin (build.gradle.kts) and Groovy (build.gradle) templates and is
safe to run repeatedly.
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent
if not (root / "android/key.properties").exists():
    print("android/key.properties not found - keeping the default (debug-key) signing.")
    sys.exit(0)

kts = root / "android/app/build.gradle.kts"
groovy = root / "android/app/build.gradle"

if kts.exists():
    path, s = kts, kts.read_text(encoding="utf-8")
    if "keyProperties" in s:
        print("already configured:", path.name)
        sys.exit(0)
    imports = "import java.util.Properties\nimport java.io.FileInputStream\n\n"
    loader = '''val keyProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) load(FileInputStream(f))
}

'''
    signing = '''    signingConfigs {
        create("release") {
            keyAlias = keyProperties["keyAlias"] as String
            keyPassword = keyProperties["keyPassword"] as String
            storeFile = file(keyProperties["storeFile"] as String)
            storePassword = keyProperties["storePassword"] as String
        }
    }

'''
    s = imports + s
    s, n0 = re.subn(r"\nandroid\s*\{", lambda m: "\n" + loader + "android {", s, count=1)
    s, n1 = re.subn(r"(\n\s*)buildTypes\s*\{", lambda m: "\n" + signing + m.group(1).lstrip("\n") + "buildTypes {", s, count=1)
    s, n2 = re.subn(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)', 'signingConfig = signingConfigs.getByName("release")', s)
elif groovy.exists():
    path, s = groovy, groovy.read_text(encoding="utf-8")
    if "keyProperties" in s:
        print("already configured:", path.name)
        sys.exit(0)
    loader = '''def keyProperties = new Properties()
def keyPropertiesFile = rootProject.file('key.properties')
if (keyPropertiesFile.exists()) {
    keyProperties.load(new FileInputStream(keyPropertiesFile))
}

'''
    signing = '''    signingConfigs {
        release {
            keyAlias keyProperties['keyAlias']
            keyPassword keyProperties['keyPassword']
            storeFile keyProperties['storeFile'] ? file(keyProperties['storeFile']) : null
            storePassword keyProperties['storePassword']
        }
    }

'''
    s, n0 = re.subn(r"\nandroid\s*\{", lambda m: "\n" + loader + "android {", s, count=1)
    s, n1 = re.subn(r"(\n\s*)buildTypes\s*\{", lambda m: "\n" + signing + m.group(1).lstrip("\n") + "buildTypes {", s, count=1)
    s, n2 = re.subn(r"signingConfig\s+signingConfigs\.debug", "signingConfig signingConfigs.release", s)
else:
    print("error: no android/app/build.gradle(.kts) found - run scripts/prepare_platforms first")
    sys.exit(1)

if n0 != 1 or n1 != 1 or n2 < 1:
    print("error: could not patch %s automatically (buildTypes=%d, signingConfig=%d)." % (path.name, n1, n2))
    print("Follow the manual steps in docs/ANDROID.md#signing instead.")
    sys.exit(1)
path.write_text(s, encoding="utf-8")
print("release signing enabled in", path.name)
