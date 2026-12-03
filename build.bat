@echo off
setlocal EnableExtensions EnableDelayedExpansion
title SpendScope - one-click Android + iOS build
cd /d "%~dp0"
set "ROOT=%~dp0"

echo.
echo  ============================================================
echo   SpendScope  -  one-click build (Flutter)
echo   Android: dist\  (arm64-v8a, armeabi-v7a, x86_64 + universal)
echo   iOS:     dist\  (Xcode-ready project .zip - see step 7)
echo  ============================================================
echo.

set "TOOLS=%LOCALAPPDATA%\SpendScopeTools"
set "WORK=C:\ss_build"
if not exist "%TOOLS%" mkdir "%TOOLS%"
if not exist "%WORK%" mkdir "%WORK%"

rem ---- Flutter plugins need symlinks. Windows allows them WITHOUT administrator rights
rem ---- once "Developer Mode" is on (one-time setting). We only check, we never elevate.
call :check_symlink
if not errorlevel 1 goto :symlink_ok
echo  NOTE: Windows "Developer Mode" is OFF. Flutter needs it to build apps that use plugins.
echo        It is a one-time switch. Settings is opening now:
echo          Settings ^> System ^> For developers ^> Developer Mode = ON
echo        Turn it on, then come back here and press any key.
start "" ms-settings:developers
pause >nul
call :check_symlink
if not errorlevel 1 goto :symlink_ok
echo.
echo  Developer Mode still looks OFF - continuing anyway. If the build later stops with
echo  "Building with plugins requires symlink support", enable it and run build.bat again.
echo.
:symlink_ok

rem ================= 1/7  Java 17 =================
echo [1/7] Java 17
if exist "%TOOLS%\jdk\bin\java.exe" goto :have_jdk
echo       downloading Temurin JDK 17 ...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; Invoke-WebRequest 'https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jdk/hotspot/normal/eclipse' -OutFile '%TOOLS%\jdk.zip'; if (Test-Path '%TOOLS%\jdk_tmp') {Remove-Item '%TOOLS%\jdk_tmp' -Recurse -Force}; Expand-Archive '%TOOLS%\jdk.zip' '%TOOLS%\jdk_tmp' -Force; $d = Get-ChildItem '%TOOLS%\jdk_tmp' | Select-Object -First 1; Move-Item $d.FullName '%TOOLS%\jdk'; Remove-Item '%TOOLS%\jdk_tmp','%TOOLS%\jdk.zip' -Recurse -Force"
if not exist "%TOOLS%\jdk\bin\java.exe" goto :fail_jdk
:have_jdk
set "JAVA_HOME=%TOOLS%\jdk"
set "PATH=%JAVA_HOME%\bin;%PATH%"

rem ================= 2/7  Android SDK =================
echo [2/7] Android SDK
set "ANDROID_HOME=%TOOLS%\android-sdk"
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
if exist "%ANDROID_HOME%\cmdline-tools\latest\bin\sdkmanager.bat" goto :have_sdk
echo       downloading command-line tools ...
if not exist "%ANDROID_HOME%\cmdline-tools" mkdir "%ANDROID_HOME%\cmdline-tools"
if exist "%ANDROID_HOME%\cmdline-tools\tmp" rmdir /s /q "%ANDROID_HOME%\cmdline-tools\tmp"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; Invoke-WebRequest 'https://dl.google.com/android/repository/commandlinetools-win-11076708_latest.zip' -OutFile '%TOOLS%\cmdtools.zip'; Expand-Archive '%TOOLS%\cmdtools.zip' '%ANDROID_HOME%\cmdline-tools\tmp' -Force; Move-Item '%ANDROID_HOME%\cmdline-tools\tmp\cmdline-tools' '%ANDROID_HOME%\cmdline-tools\latest'; Remove-Item '%ANDROID_HOME%\cmdline-tools\tmp','%TOOLS%\cmdtools.zip' -Recurse -Force"
if not exist "%ANDROID_HOME%\cmdline-tools\latest\bin\sdkmanager.bat" goto :fail_sdk
:have_sdk
set "PATH=%ANDROID_HOME%\cmdline-tools\latest\bin;%ANDROID_HOME%\platform-tools;%PATH%"

rem -- Accept the SDK licences by writing their hash files. This needs NO interactive prompt,
rem -- which is what made the old script look frozen (sdkmanager was waiting for a "y" with its output hidden).
if not exist "%ANDROID_HOME%\licenses" mkdir "%ANDROID_HOME%\licenses"
(
echo.
echo 8933bad161af4178b1185d1a37fbf41ea5269c55
echo d56f5187479451eabf01fb78af6dfcb131a6481e
echo 24333f8a63b6825ea9c5514f83c2829b004d1fee
) > "%ANDROID_HOME%\licenses\android-sdk-license"
(
echo.
echo 84831b9409646a918e30573bab4c9c91346d8abd
) > "%ANDROID_HOME%\licenses\android-sdk-preview-license"

rem -- Answers for any prompt that might still appear (read from a FILE, so nothing can ever wait on the keyboard).
(for /l %%i in (1,1,50) do @echo y) > "%TOOLS%\yes.txt"

if exist "%ANDROID_HOME%\platform-tools\adb.exe" goto :have_pt
echo       installing platform-tools ^(small download, progress is shown^) ...
call sdkmanager --sdk_root="%ANDROID_HOME%" "platform-tools" < "%TOOLS%\yes.txt"
if errorlevel 1 echo       ^(platform-tools could not be installed - not needed for building, continuing^)
:have_pt

rem ================= 3/7  Flutter =================
echo [3/7] Flutter SDK
where flutter >nul 2>&1
if not errorlevel 1 goto :have_flutter
if exist "%TOOLS%\flutter\bin\flutter.bat" goto :flutter_local
where git >nul 2>&1
if errorlevel 1 goto :fail_git
echo       cloning Flutter (stable) - this takes a few minutes the first time ...
git clone https://github.com/flutter/flutter.git -b stable --depth 1 "%TOOLS%\flutter"
if errorlevel 1 goto :fail_flutter
:flutter_local
set "PATH=%TOOLS%\flutter\bin;%PATH%"
:have_flutter
call flutter --version
if errorlevel 1 goto :fail_flutter

rem ================= 4/7  Configure =================
echo [4/7] Configuring Flutter
call flutter config --no-analytics >nul 2>&1
call flutter config --android-sdk "%ANDROID_HOME%" --jdk-dir "%JAVA_HOME%" >nul 2>&1

rem ================= 5/7  Prepare a clean working copy =================
echo [5/7] Preparing project (short path avoids Windows path-length / OneDrive problems)
robocopy "%ROOT%." "%WORK%\src" /MIR /XD build .dart_tool .git android ios dist /XF *.apk *.ipa /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 goto :fail_copy
cd /d "%WORK%\src"
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\prepare_platforms.ps1
if errorlevel 1 goto :fail_prepare
call flutter pub get
if errorlevel 1 goto :fail_pub
if "%SKIP_TESTS%"=="1" goto :skip_tests
echo       running unit tests ...
call flutter test
if errorlevel 1 echo       WARNING: some unit tests failed - building anyway.
:skip_tests
where python >nul 2>&1
if errorlevel 1 goto :no_signing
if not exist android\key.properties goto :no_signing
python scripts\enable_release_signing.py
:no_signing

rem ================= 6/7  Build Android =================
echo [6/7] Building release APKs  (first run downloads Gradle + NDK: can take 10-20 min, the console keeps updating)
for /f "tokens=2 delims=: " %%v in ('findstr /b "version:" pubspec.yaml') do set "VER=%%v"
for /f "delims=+" %%a in ("!VER!") do set "VER=%%a"
set "OUT=build\app\outputs\flutter-apk"

call flutter build apk --release --split-per-abi --split-debug-info=build\symbols
if errorlevel 1 goto :fail_build
if exist "%ROOT%dist" rmdir /s /q "%ROOT%dist"
mkdir "%ROOT%dist"
copy /y "%OUT%\app-arm64-v8a-release.apk"   "%ROOT%dist\SpendScope-!VER!-arm64-v8a.apk"   >nul
copy /y "%OUT%\app-armeabi-v7a-release.apk" "%ROOT%dist\SpendScope-!VER!-armeabi-v7a.apk" >nul
copy /y "%OUT%\app-x86_64-release.apk"      "%ROOT%dist\SpendScope-!VER!-x86_64.apk"      >nul

call flutter build apk --release --split-debug-info=build\symbols
if errorlevel 1 goto :fail_build
copy /y "%OUT%\app-release.apk" "%ROOT%dist\SpendScope-!VER!-universal.apk" >nul

if not "%BUILD_AAB%"=="1" goto :ios_package
call flutter build appbundle --release --split-debug-info=build\symbols
if not errorlevel 1 copy /y "build\app\outputs\bundle\release\app-release.aab" "%ROOT%dist\SpendScope-!VER!.aab" >nul

rem ================= 7/7  iOS project package =================
rem Apple only lets iOS apps be compiled on a Mac (Xcode). Windows cannot produce an .ipa, so we
rem hand over a clean, ready-to-build iOS project zip plus instructions for the Mac.
:ios_package
echo [7/7] Packaging the iOS project (compiled later on a Mac)
set "IOSPKG=%WORK%\ios_pkg"
if exist "%IOSPKG%" rmdir /s /q "%IOSPKG%"
robocopy "%WORK%\src" "%IOSPKG%\spendscope_ios" /E /XD build .dart_tool .git .idea android dist Pods /XF Generated.xcconfig flutter_export_environment.sh .flutter-plugins .flutter-plugins-dependencies *.apk *.ipa /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 goto :ios_failed
if not exist "%IOSPKG%\spendscope_ios\ios\Runner.xcodeproj" goto :ios_failed
(
echo SpendScope - iOS project ^(prepared on Windows^)
echo ==============================================
echo Apple only allows iOS apps to be compiled on a Mac with Xcode, so the final step happens there.
echo.
echo On the Mac:
echo   1. Install Xcode from the App Store, open it once, accept the licence.
echo   2. Install Flutter:  https://docs.flutter.dev/get-started/install/macos
echo   3. Install CocoaPods if you do not have it:  brew install cocoapods
echo   4. Unzip this folder, open Terminal inside it and run:
echo          bash scripts/build_ios.sh
echo      Result: dist/SpendScope-VERSION-unsigned.ipa
echo.
echo Or to run it on an iPhone from Xcode:
echo          flutter pub get
echo          open ios/Runner.xcworkspace
echo      then choose your Apple ID under Signing and Capabilities, and press Run.
echo.
echo No Mac?  Push the project to GitHub and run  Actions - iOS  ^(see docs/IOS.md^).
echo Installing the unsigned .ipa on an iPhone: Sideloadly or AltStore, see docs/IOS.md.
) > "%IOSPKG%\spendscope_ios\BUILD_IOS_ON_MAC.txt"
powershell -NoProfile -ExecutionPolicy Bypass -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::CreateFromDirectory('%IOSPKG%\spendscope_ios', '%ROOT%dist\SpendScope-!VER!-ios-project.zip', [IO.Compression.CompressionLevel]::Optimal, $true)"
if errorlevel 1 goto :ios_failed
rmdir /s /q "%IOSPKG%" >nul 2>&1
goto :done
:ios_failed
echo       WARNING: could not create the iOS project zip - the Android APKs are fine.

:done
echo.
echo  ============================================================
echo   DONE.  Your files are in:  %ROOT%dist
echo   Android: install SpendScope-!VER!-arm64-v8a.apk on almost any phone
echo            not sure?  use the -universal.apk
echo   iOS:     SpendScope-!VER!-ios-project.zip  - copy to a Mac and follow
echo            BUILD_IOS_ON_MAC.txt inside it ^(or use GitHub Actions^)
echo  ============================================================
dir /b "%ROOT%dist"
explorer "%ROOT%dist"
pause
exit /b 0

rem ---------------- helpers ----------------
:check_symlink
set "SLD=%TEMP%\ss_symtest"
if exist "%SLD%" rmdir /s /q "%SLD%" >nul 2>&1
mkdir "%SLD%\target" >nul 2>&1
mklink /D "%SLD%\link" "%SLD%\target" >nul 2>&1
set "SLRC=!errorlevel!"
rmdir /s /q "%SLD%" >nul 2>&1
exit /b !SLRC!

rem ---------------- errors ----------------
:fail_jdk
echo ERROR: could not download/extract Java. Check your internet connection and try again.
goto :fail
:fail_sdk
echo ERROR: could not set up the Android command-line tools.
goto :fail
:fail_git
echo ERROR: Flutter is not installed and Git was not found. Install Git from https://git-scm.com or install Flutter from https://docs.flutter.dev/get-started/install and run this file again.
goto :fail
:fail_flutter
echo ERROR: Flutter setup failed.
goto :fail
:fail_copy
echo ERROR: could not copy the project to %WORK%\src
goto :fail
:fail_prepare
echo ERROR: could not generate the Android/iOS platform folders.
goto :fail
:fail_pub
echo ERROR: "flutter pub get" failed (needs internet access to pub.dev).
goto :fail
:fail_build
echo ERROR: the Flutter build failed - see the messages above.
echo        If you see "requires symlink support", turn on Windows Developer Mode and run build.bat again.
:fail
echo.
pause
exit /b 1
