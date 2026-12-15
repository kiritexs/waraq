# Releasing Waraq

How a Waraq release is built, signed and published, and how the in-app
updater trusts it. The updater is the `app_self_update` package, set up the
same way as Tilawa's.

- **Windows:** the installer (`windows/installer/waraq.iss`) is built on
  GitHub Actions. Waraq downloads it, checks it, runs it silently with
  `/UPDATE`, and quits; the installer reopens Waraq.
- **Android:** the APKs are built and signed on the owner's PC. Waraq
  downloads the one for the phone's processor, checks it, and Android's own
  install box opens.
- **Signing:** every release carries a `release.json`, signed on the
  owner's PC. Waraq installs only files that release lists, signed by a key
  it trusts (`lib/core/app_update/release_keys.dart`). No key is ever on
  GitHub.

## One-time setup

Keep every key file and password **out of the repository and out of CI**.
Store a copy of each key on a second drive (a USB stick).

### Signing keys (the updater)

Two Ed25519 keys: a **main** key that signs releases, and a **backup** that
takes over if the main is lost. Each is encrypted with its own passphrase.

```powershell
New-Item -ItemType Directory -Force "$env:USERPROFILE\.waraq-keys"
dart run app_self_update:sign new-key --key "$env:USERPROFILE\.waraq-keys\waraq-update-main.key"
dart run app_self_update:sign new-key --key "$env:USERPROFILE\.waraq-keys\waraq-update-backup.key"
```

Each command prints the key's **public** key. Put both in
`lib/core/app_update/release_keys.dart` (main first), with the date. Until
then the updater stays off: it offers nothing rather than trust an unsigned
release.

### Key check

Proves the public keys in the build are really yours (a typo would
otherwise break every update). Sign one small file with each key, once:

```powershell
dart run app_self_update:sign sign --key "$env:USERPROFILE\.waraq-keys\waraq-update-main.key" `
  --app waraq --version 0.1.0 --manifest test\fixtures\release_keys\release-main.json `
  --file windows-x64=test\fixtures\release_keys\key-check.txt
dart run app_self_update:sign sign --key "$env:USERPROFILE\.waraq-keys\waraq-update-backup.key" `
  --app waraq --version 0.1.0 --manifest test\fixtures\release_keys\release-backup.json `
  --file windows-x64=test\fixtures\release_keys\key-check.txt
```

`test/core/app_update/release_key_signature_test.dart` then checks each
key in `release_keys.dart` verifies its own signature and not the other's.
The two `.json` files hold only signatures, nothing secret: commit them.

### Android signing

Android installs an update only when it is signed with the same key as the
installed app, so every release APK must use one key, forever.

```powershell
& "X:\Flutter_dev\Android_studio\jbr\bin\keytool.exe" -genkeypair -v `
  -keystore "$env:USERPROFILE\.waraq-keys\waraq-release.jks" `
  -alias waraq -keyalg RSA -keysize 4096 -validity 36500
```

Then write `android\key.properties` (git-ignored) with your own passwords:

```
storePassword=…
keyPassword=…
keyAlias=waraq
storeFile=C:\\Users\\<you>\\.waraq-keys\\waraq-release.jks
```

`android/app/build.gradle.kts` reads it. Without it a release build falls
back to the debug key (so `flutter run --release` still works), and
`tool/build_android.ps1` refuses to build a release.

A phone with a debug-signed Waraq can't take a release-signed one: export
a backup (Settings → Backup), uninstall once, install the release, restore.

## Each release

1. Set `version:` in `pubspec.yaml` (`0.2.0+2`: the part after `+` must
   go up every release), commit and push.
2. Tag it and push the tag:
   ```powershell
   git tag v0.2.0
   git push origin v0.2.0
   ```
3. GitHub → Actions → **Release** → Run workflow, with that tag. It checks
   the tag against `pubspec.yaml`, runs analyze and the tests, builds the
   Windows installer, and creates a **draft** release with
   `SHA256SUMS.txt`.
4. Build the Android APKs on your PC and add them to the draft:
   ```powershell
   powershell -ExecutionPolicy Bypass -File tool\build_android.ps1
   gh release upload v0.2.0 build\android-release\*.apk
   ```
5. Download the installer from the draft, so it can be signed:
   ```powershell
   gh release download v0.2.0 --pattern "Waraq-Setup-*.exe" --dir build\release-files
   ```
6. Sign the release with the **main** key. It asks for the passphrase,
   signs each file, and uploads `release.json` to the draft; it refuses a
   release that is already published:
   ```powershell
   dart run app_self_update:sign sign-github --key "$env:USERPROFILE\.waraq-keys\waraq-update-main.key" `
     --app waraq --repo kiritexs/waraq --tag v0.2.0 `
     --file windows-x64=build\release-files\Waraq-Setup-0.2.0.2.exe `
     --file android-arm64-v8a=build\android-release\Waraq-0.2.0-arm64-v8a.apk `
     --file android-armeabi-v7a=build\android-release\Waraq-0.2.0-armeabi-v7a.apk `
     --file android-x86_64=build\android-release\Waraq-0.2.0-x86_64.apk
   ```
   (The installer's name carries the build number from `pubspec.yaml`:
   check the file name `gh release download` saved.)
7. Read the draft over, then **Publish** it on GitHub. Waraq offers it on
   the systems its `release.json` has a signed file for, within a day (or
   at once with About → Check for updates).

## If a key is lost or leaked

- **Main key lost:** sign releases with the backup key; nothing changes
  for people, since every build already trusts it. Make a new backup key
  and add it to `release_keys.dart` in the next release.
- **A key leaked:** remove it from `release_keys.dart` in the next release,
  signed with the other key. Builds before that still trust the leaked key,
  so make that release soon and ask people to update.
- **Android keystore lost:** installed copies can't be updated any more;
  people have to uninstall and install again. There is no fix but keeping
  the copy safe.

## Windows details

- The installer is per-user only (`%LOCALAPPDATA%\Programs\Waraq`), so the
  updater can replace it without an administrator prompt.
- `AppId` in `waraq.iss` must never change: Windows finds the existing
  install by it.
- The version is read from the built `waraq.exe`, so it always matches
  `pubspec.yaml`.
- `/UPDATE` makes the installer wait (up to a minute) for Waraq to quit —
  the single-instance mutex in `windows/runner/main.cpp` — and reopen it
  afterwards; `/NORELAUNCH` leaves it closed.
- The installer isn't code-signed, so Windows SmartScreen warns the first
  time ("More info" → "Run anyway").
