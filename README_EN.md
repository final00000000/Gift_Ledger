# 📱 Gift Ledger

<div align="center">

![Version](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffinal00000000%2FGift_Ledger%2Fmaster%2Fversion.json&query=%24.version&label=version&color=blue)
![Flutter](https://img.shields.io/badge/Flutter-3.38.6-02569B?logo=flutter)
![License](https://img.shields.io/badge/License-MIT-green.svg)
![Platform](https://img.shields.io/badge/platform-Android%20%7C%20Windows%20%7C%20Web%20%7C%20iOS-lightgrey)

A simple and elegant gift money tracking app for managing social gift exchanges.
Android and Windows now support **in-app update checks**.

English | [简体中文](./README.md)

</div>

---

## 📑 Table of Contents

- [Download](#-download)
- [Features](#-features)
- [Screenshots](#-screenshots)
- [Tech Stack](#-tech-stack)
- [Changelog](#-changelog)
- [Build Guide](#-build-guide)
- [Support](#-support)

---

## 🚀 Download

| Platform | Link | Notes |
|----------|------|------|
| **Android** | [📦 APK Download](https://github.com/final00000000/Gift_Ledger/releases/latest) | Supports in-app updates; Releases only include ARMv7 / ARM64 APKs and exclude x86 / x86_64 |
| **Windows** | [📦 EXE Installer Download](https://github.com/final00000000/Gift_Ledger/releases/latest) | Recommended for upgrade and in-app installer handoff |
| **Web** | [🔨 Build locally](./docs/BUILD_EN.md#-web) | Deploy the build to static hosting; this Release does not include a Web ZIP |
| **iOS** | [📦 IPA Download](https://github.com/final00000000/Gift_Ledger/releases/latest) | Provides an unsigned IPA for developer-side signing or verification only; no in-app update support |

Export a complete JSON backup before upgrading, including images if your ledger has receipts.
**Android 1.4.0 and earlier used debug signing**; the first upgrade to a fixed-signing build requires
a backup, uninstalling the old app, and installing the new APK. Fixed-signing releases can be installed in place.
Read the [release notes](./RELEASE_NOTES.md) before installation; the iOS IPA requires signing before use.

---

## ✨ Features

- **Balance Overview**: Visual stats and trend charts
- **Quick Bookkeeping**: Events, relationships, and lunar date support
- **Social Tracking**: Contact profiles, aliases, explicit identity selection, manual merging, and return-gift reminders
- **Event Books**: Paste and review guest lists, enter records in batches, reconcile payment channels, and close books
- **Receipts**: Image attachments, thumbnails, and image recovery with complete backups
- **Backups**: Excel/JSON export; JSON restore previews, deduplication, and recovery snapshots
- **Privacy**: Mask names, amounts, notes, searches, editing forms, and receipts together
- **App Updates**: Android and Windows support in-app checks, ignore-this-version, and red-dot reminders

Details: [docs/FEATURES_EN.md](./docs/FEATURES_EN.md)

---

## 📸 Screenshots

<details>
<summary>Click to expand screenshots</summary>

| Home | Add Record |
|:---:|:---:|
| ![Home](screenshots/home.jpg) | ![Add Record](screenshots/add_record.jpg) |

| Statistics |
|:---:|:---:|
| ![Statistics](screenshots/statistics.jpg) |

| Settings |
|:---:|
| ![Settings](screenshots/settings.jpg) |

</details>

---

## 🛠️ Tech Stack

- **Framework**: Flutter 3.38.6 (current validated build and release version)
- **Language**: Dart (bundled with Flutter)
- **Database**: SQLite (sqflite)
- **UI**: Material Design 3
- **Export**: Excel / JSON

---

## 📋 Changelog

**v1.4.0 (2026-11-29)**
- ✨ Add contact profiles and merging, event reconciliation and closing, pasted lists, image receipts, and reliable backup recovery
- 🔐 Mask names, notes, searches, and receipts together with amounts
- 🎨 Redesign the five feature areas with warm white and vermilion styling, including narrow screens and larger text
- ⚡ Reduce duplicate refreshes, batch-query overhead, and image loading; see the benchmark report for remaining limits
- 🐛 Fix the production update source and version sync script while retaining Android / Windows / iOS asset naming

**v1.3.2 (2026-03-26)**
- ✨ Show note previews and status markers directly in list cards
- ✨ Improve note input with multiline support, length limit, and better save flow
- ✨ Integrate update entry points in Settings / About with ignore-version and red-dot reminders
- 🐛 Fix repeated installer relaunch after cancel and stabilize Windows installer publishing
- 📦 Unify Android / Windows artifact naming, version rules, update manifest generation, and Android ABI publishing rules

**v1.2.8 (2026-02-28)**
- Add GitHub shortcut in Settings
- Upgrade build toolchain (AGP 8.9.1 / Gradle 8.11.1)

👉 [Full changelog](./CHANGELOG.md)

---

## 🔨 Build Guide

See: [docs/BUILD_EN.md](./docs/BUILD_EN.md)

---

## 💬 Support

- 🐛 [Open an Issue](https://github.com/final00000000/Gift_Ledger/issues)
- ⭐ Star the repo if this helps
