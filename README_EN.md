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
- [Roadmap](#-roadmap)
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
- **Theme**: Light, dark, and system-following modes across Android, iOS, Windows, and Web shells
- **Flow Refresh**: A unified dual-track refresh interaction with failure retention and retry across the main data pages
- **Efficient Statistics**: Aggregated statistics queries, hidden-tab refresh suspension, and improved large-ledger Web IndexedDB paths

Details: [docs/FEATURES_EN.md](./docs/FEATURES_EN.md)

---

## 🗺️ Roadmap

### Completed in v2.0.0

- **Large-ledger performance**: Improved paging, statistics queries, and backup preflight. In a Windows-host synthetic benchmark with 50,000 records, median repeated-preflight time decreased from about 9.9 seconds to 6.3 seconds. This does not represent mobile-device performance.
- **Platform validation**: An Android API 36 emulator completed an in-place upgrade while retaining a test record. The Windows Release build and an isolated launch smoke test with a fresh empty database succeeded without accessing the existing local ledger. No interactive Windows UI review was performed. iOS testing was skipped.
- **Data migration**: Added guidance for legacy backup formats and Excel export filters by year and event book.

### Next

- **Cloud sync**: Multi-device synchronization with clear conflict handling and recovery.

Future priorities may change based on real ledger sizes, platform feedback, and validation results.

---

## 📸 Screenshots

<details>
<summary>Click to expand screenshots</summary>

These images show real app screens populated with fictional preview data.

| Home | Gift Records |
|:---:|:---:|
| ![Home](screenshots/home.png) | ![Gift Records](screenshots/records.png) |

| Add Gift | Statistics |
|:---:|:---:|
| ![Add Gift](screenshots/add_record.png) | ![Statistics](screenshots/statistics.png) |

| Contacts | Event Book |
|:---:|:---:|
| ![Contacts](screenshots/contacts.png) | ![Contact ledger](screenshots/contact_detail.png) |

| Event Book | Batch Entry |
|:---:|:---:|
| ![Event Book](screenshots/event_book.png) | ![Batch entry](screenshots/batch_add.png) |

| Paste and Review a Guest List | Payment Reconciliation |
|:---:|:---:|
| ![Paste and review a guest list](screenshots/paste_reconciliation.png) | ![Event payment reconciliation](screenshots/reconciliation.png) |

| Backup Restore Preview | Settings and Themes |
|:---:|:---:|
| ![Backup restore preview](screenshots/backup_restore.png) | ![Settings and themes](screenshots/settings.png) |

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

**v2.0.1 (2026-12-21)**
- 🐛 Show the full release-notes summary in the update dialog with bounded height and inner vertical scrolling
- 🔐 Reuse the fixed release signing config for local Android debug/profile builds when available

**v2.0.0 (2026-12-19)**
- See the [full changelog](./CHANGELOG.md) for details.

**v1.5.3 (2026-12-17)**
- 🪟 Compact update dialog with a 5-line release-notes summary that fits on one screen
- ⚡ GitHub release downloads prefer built-in mirrors and fall back to the direct URL

**v1.5.2 (2026-12-16)**
- 🎨 Vertical theme selector layout and a warm ink, vermilion and gold dark palette
- ✨ Consistent double-back exit confirmation across Home, Statistics and Settings tabs
- 🐛 Fixed splash font fallback and unified native Android / iOS launch screens
- 🐛 Fixed the missing “再返回一次退出随礼记” hint on Statistics and Settings tabs

**v1.5.1 (2026-12-16)**
- 👤 Safely delete a contact from its detail page with a related-record count confirmation; block deletion while closed event books still reference it
- 🔔 Summarize release highlights in the update dialog and hide APK, build number, and other release metadata
- 🔐 Keep privacy hidden when secure storage fails with retry support, isolate background initialization failures, and prevent async updates after pages are disposed
- 🔄 Stop counting pinned-header expansion and scroll-to-top motion as pull-to-refresh; only count overscroll distance at the top
- 🎁 Synchronize return-gift links in both directions, validate backup links, and limit backup/import amounts to two decimal places
- 🧪 Add regression coverage for refresh gestures, security unlock, backup validation, storage, update dialog, and page lifecycle

**v1.5.0 (2026-12-14)**
- 🎨 Add light, dark, and system theme modes across pages, overlays, gallery previews, and platform startup shells while preserving active form and business state
- ✨ Unify the red-and-gold dual-track refresh interaction across home, statistics, contacts, event books, pending records, and ledger lists with retry and stale-content protection
- ⚡ Use aggregated statistics queries and split Web IndexedDB access paths to reduce duplicate hidden-tab refreshes and improve large-ledger access
- 🔐 Prefer the external release-signing repository locally and verify the certificate fingerprint before creating an upgrade package
- 🧪 Add regression coverage for themes, refresh motion, statistics, import/export, and security unlock flows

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
