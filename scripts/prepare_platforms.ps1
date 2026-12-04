# Generates the android\ and ios\ folders (not stored in git) and applies our fix-ups. Idempotent.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Flutter was not found on PATH.' }

# `flutter create .` must never touch our own sources: back them up and put them back.
$bk = Join-Path $env:TEMP ("ss_bk_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $bk | Out-Null
foreach ($f in 'pubspec.yaml', 'analysis_options.yaml', 'README.md') { if (Test-Path $f) { Copy-Item $f $bk } }
Copy-Item lib (Join-Path $bk 'lib') -Recurse
if (Test-Path test) { Copy-Item test (Join-Path $bk 'test') -Recurse }

& flutter create --platforms=android,ios --org app.spendscope --project-name spendscope --no-pub . | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'flutter create failed' }

foreach ($f in 'pubspec.yaml', 'analysis_options.yaml', 'README.md') { if (Test-Path (Join-Path $bk $f)) { Copy-Item (Join-Path $bk $f) . -Force } }
Copy-Item (Join-Path $bk 'lib\*') lib -Recurse -Force
if (Test-Path (Join-Path $bk 'test')) { Copy-Item (Join-Path $bk 'test\*') test -Recurse -Force }
Remove-Item $bk -Recurse -Force

# ---- Android: INTERNET permission + app name ----
$manifest = 'android\app\src\main\AndroidManifest.xml'
if (Test-Path $manifest) {
  $s = [IO.File]::ReadAllText((Resolve-Path $manifest))
  if ($s -notmatch 'android.permission.INTERNET') {
    $s = ([regex]'<application').Replace($s, '<uses-permission android:name="android.permission.INTERNET"/>' + "`n    <application", 1)
  }
  $s = ([regex]'android:label="[^"]*"').Replace($s, 'android:label="SpendScope"', 1)
  [IO.File]::WriteAllText((Resolve-Path $manifest), $s, (New-Object Text.UTF8Encoding($false)))
  Write-Host 'patched AndroidManifest.xml'
}

# ---- iOS: display name ----
$plist = 'ios\Runner\Info.plist'
if (Test-Path $plist) {
  $s = [IO.File]::ReadAllText((Resolve-Path $plist))
  foreach ($k in 'CFBundleDisplayName', 'CFBundleName') {
    $s = [regex]::Replace($s, "(<key>$k</key>\s*<string>)[^<]*(</string>)", '${1}SpendScope${2}')
  }
  [IO.File]::WriteAllText((Resolve-Path $plist), $s, (New-Object Text.UTF8Encoding($false)))
}

# ---- stock test references a MyApp class that does not exist here ----
$wt = 'test\widget_test.dart'
if ((Test-Path $wt) -and ((Get-Content $wt -Raw) -match 'MyApp')) { Remove-Item $wt }
# ---- app icon (from app-icon.png + assets\icon\icon-foreground.png) for Android and iOS ----
& flutter pub get | Out-Null
& dart run flutter_launcher_icons
if ($LASTEXITCODE -ne 0) { Write-Warning 'Could not generate launcher icons - the app will use the default Flutter icon.' }
Write-Host 'Platform folders ready.'
