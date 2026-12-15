# Builds Waraq for Windows in release mode and packs it into an installer.
#   powershell -ExecutionPolicy Bypass -File windows\installer\build.ps1
# Needs Flutter and Inno Setup 6 (winget install JRSoftware.InnoSetup).
# The release workflow (.github/workflows/release.yml) runs this too.

$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
Set-Location $root

# From clean: Flutter never deletes an asset that was removed from
# pubspec.yaml out of an old build folder, and everything left there
# would ship (seen 2026-12-15: old test pages and an old license text).
flutter clean
if ($LASTEXITCODE -ne 0) { throw 'flutter clean failed' }

flutter build windows --release
if ($LASTEXITCODE -ne 0) { throw 'flutter build failed' }

# The Microsoft C++ runtime the app needs, next to waraq.exe, as Flutter's
# Windows deployment guide says: without it Waraq doesn't start on a PC
# that lacks the Visual C++ Redistributable.
$release = Join-Path $root 'build\windows\x64\runner\Release'
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
  $from = Join-Path "$env:WINDIR\System32" $dll
  if (-not (Test-Path $from)) { throw "$dll not found in System32" }
  Copy-Item $from $release -Force
}

$iscc = @(
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
  "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
  "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 not found: winget install JRSoftware.InnoSetup' }

& $iscc "$PSScriptRoot\waraq.iss"
if ($LASTEXITCODE -ne 0) { throw 'installer build failed' }
Get-ChildItem (Join-Path $root 'build\installer\*.exe') |
  Sort-Object LastWriteTime | Select-Object -Last 1
