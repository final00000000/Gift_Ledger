# 🔨 Build Guide

This document explains how to build Gift Ledger locally and in GitHub Actions.

Current stable version: `1.5.0+1050099`; Release tag: `v1.5.0`.

---

## ✅ Requirements

- **Flutter SDK**: 3.38.6, the validated version pinned in CI
- **Git**
- **Android**: Android Studio / Android SDK (API 21+)
- **Windows**: Visual Studio 2022 with C++ desktop workload
- **iOS**: macOS + Xcode 14+ + CocoaPods

---

## 🚀 Quick Start

```bash
git clone https://github.com/final00000000/Gift_Ledger.git
cd Gift_Ledger
flutter pub get
flutter doctor
```

---

## 🤖 Android

### Rules

- Official releases now publish **split APKs only**
- Only **armeabi-v7a** and **arm64-v8a** are kept
- **x86 / x86_64 / universal.apk are no longer published**
- The same ABI rule applies to local builds and GitHub Actions

### Release signing (fixed release keystore)

Android releases must use a fixed release keystore. Only matching signatures can install over an
existing app; an ephemeral debug signature makes the system reject in-app updates.

Local builds first read the sibling `Gift_Ledger-signing` repository so that the private key
does not need to be copied into the application workspace:

```text
Android/
├── Gift_Ledger/
└── Gift_Ledger-signing/
    ├── keystore.properties
    └── gift-ledger-release.jks
```

Set `GIFT_LEDGER_SIGNING_REPO` to override the sibling path. As a fallback, configure the
gitignored `android/key.properties`:

```properties
storeFile=D:/path/to/gift-ledger-release.jks
storePassword=******
keyAlias=gift-ledger
keyPassword=******
```

Missing release signing configuration makes `release` builds fail. The build never falls back
to an ephemeral debug signature.

GitHub Actions `publish-updates.yml` reads these repository secrets:

- `ANDROID_KEYSTORE_BASE64`: base64 of the keystore (`base64 -w0 gift-ledger-release.jks` in Git Bash)
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

The Android release job fails when any secret is missing and verifies the built APK certificate
against the keystore, so it cannot silently publish a debug-signed build again.

> ⚠️ **1.4.0 and earlier used debug signing, and those private keys were not retained.**
> The first upgrade from those versions to a fixed-signing build will be rejected by the system.
> Export a complete JSON backup (including receipt images), uninstall the old app, then install the
> new APK. Later releases can be installed in place.

**Back up the release keystore and passwords offline; losing them prevents in-place upgrades for
all installed users.**

### Split APKs per ABI

```bash
flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64
```

Outputs:

- `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

### Release artifact naming

`publish-updates.yml` publishes:

- `gift_ledger-<channel>-android-v<version>-build<build>-armeabi-v7a.apk`
- `gift_ledger-<channel>-android-v<version>-build<build>-arm64-v8a.apk`

Notes:

- the top-level Android `downloadUrl` in the manifest points to `arm64-v8a.apk`
- newer clients read Android `variants` from the manifest and download the matching ABI package
- older clients that only understand the top-level `downloadUrl` are **not guaranteed** to stay compatible with the removed universal flow

---

## 🪟 Windows

```bash
flutter build windows --release
```

Output:

- `build/windows/x64/runner/Release/`

---

## 🔄 In-app update publishing

Manifest URL:

```text
https://raw.githubusercontent.com/final00000000/Gift_Ledger/master/releases/update-manifest.json
```

Workflow:

```text
.github/workflows/publish-updates.yml
```

It will:

1. build Android split APKs for `armeabi-v7a` and `arm64-v8a`
2. build the Windows installer
3. upload GitHub Release assets
4. generate `releases/update-manifest.json`
5. write Android `variants` so the app can resolve the correct ABI package

Both the production update source and manifest publishing use the default `master` branch.
The version sync workflow updates `version.json` from `pubspec.yaml`; release documentation must also be updated.

---

## 🌐 Web

```bash
flutter build web --release
```

Deploy `build/web/` to static hosting. The current Release does not include a Web ZIP.

---

## 🍎 iOS

> iOS distribution currently provides an **unsigned IPA** only. It is intended for developer-side signing, repackaging, or verification, and does not support in-app updates.

### Local unsigned verification

```bash
flutter pub get
flutter build ios --release --no-codesign
```

### GitHub Actions unsigned IPA build

Workflow:

```text
.github/workflows/ios_build.yml
```

Notes:

- builds `flutter build ios --release --no-codesign` on `macos-latest`
- exports an unsigned IPA automatically
- uploads the IPA as a workflow artifact
- optionally uploads it to a GitHub Release when `release_tag` is provided

For this release, set `channel=stable` and `release_tag=v1.5.0`.
The artifact is `gift_ledger-stable-ios-v1.5.0-build1050099-unsigned.ipa`.
You must sign it before installation. This is not App Store / TestFlight distribution,
and iOS is excluded from the in-app update manifest.

---

## 🚀 Prepare a Release

Before publishing a new version, run:

```bash
python tool/prepare_release.py --version 1.6.0 --date 2026-12-20
```

The script synchronizes the version, build number, release date, and artifact names across `pubspec.yaml`, `version.json`, `CHANGELOG.md`, `README.md`, `README_EN.md`, `RELEASE_NOTES.md`, `BUILD.md`, `docs/BUILD_EN.md`, and `docs/RELEASE_VERSION_RULES.md`. Use `--check` to report differences without writing files.

Changelog content is generated automatically from gitmoji commits after the previous release tag up to `HEAD`: `feat` / `perf` / `refactor` / `style` go to “Added and improved”, `fix` / `revert` go to “Fixes”, and `docs` / `ci` / `chore` / `test` / `build` / `release` are excluded. The script picks the latest `v*` tag by default or accepts `--since <tag-or-commit>`. Manually maintained sections such as verification notes in `CHANGELOG.md` are preserved. `README_EN.md` receives the version heading and full changelog link; English bullet points still require manual editing.

`releases/update-manifest.json` is written by `publish-updates.yml` after the `v*` tag release assets are published; do not edit it locally.
