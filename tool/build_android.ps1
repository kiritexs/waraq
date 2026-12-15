# Builds Waraq's release APKs, signed with the owner's release key, on the
# owner's PC (the keystore never leaves it).
#   powershell -ExecutionPolicy Bypass -File tool\build_android.ps1
# Needs android\key.properties (docs/RELEASING.md, "Android signing"). Refuses
# without it: an APK signed with another key can't update an installed
# Waraq, so the in-app updater would fail for everyone.

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

if (-not (Test-Path (Join-Path $root 'android\key.properties'))) {
  throw 'android\key.properties not found: see docs/RELEASING.md, "Android signing"'
}

$version = (Select-String -Path pubspec.yaml -Pattern '^version:\s*([^+\s]+)').Matches[0].Groups[1].Value

# From clean: Flutter never deletes an asset that was removed from
# pubspec.yaml out of an old build folder, and everything left there
# would ship (seen 2026-12-15: old test pages and an old license text).
flutter clean
if ($LASTEXITCODE -ne 0) { throw 'flutter clean failed' }

# One APK per processor (smaller downloads). Flutter gives each its own
# versionCode (processor x 1000 + build number), so an update always stays
# on the same processor's APK; never add a universal APK to a release.
flutter build apk --release --split-per-abi
if ($LASTEXITCODE -ne 0) { throw 'flutter build apk failed' }

$out = Join-Path $root 'build\android-release'
New-Item -ItemType Directory -Force $out | Out-Null
$apks = Join-Path $root 'build\app\outputs\flutter-apk'
foreach ($abi in 'arm64-v8a', 'armeabi-v7a', 'x86_64') {
  Copy-Item (Join-Path $apks "app-$abi-release.apk") (Join-Path $out "Waraq-$version-$abi.apk") -Force
}
Get-ChildItem $out\*.apk
