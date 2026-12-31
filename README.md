# Gurbani Sagar — Master Onboarding, Architecture & Developer Guide

Welcome to **Gurbani Sagar** (`com.gurbani.search`). This document is the ultimate, end-to-end developer guide for entry-level developers, new team members, and AI engineering agents working on this codebase.

---

## Table of Contents

- **Section 1**: [Project Overview](#1-project-overview)
- **Section 2**: [Onboarding Roadmap](#2-onboarding-roadmap)
- **Section 3**: [Running and Building](#3-running-and-building)
- **Section 4**: [Repository Reference](#4-repository-reference)
- **Section 5**: [Offline Databases](#5-offline-databases)
- **Section 6**: [Feature Flows](#6-feature-flows)
- **Section 7**: [Audit Report](#7-audit-report)

---

## 1. Project Overview

### **1.1 Purpose**
**Gurbani Sagar** is an offline-first, cross-platform Gurbani search engine, liturgical reading suite, and spiritual progress tracker built using **Flutter 3.50** and **Riverpod 3.x**. It provides instant, zero-lag access to Sri Guru Granth Sahib Ji, Dasam Granth, Vaaran Bhai Gurdas Ji, Nitnem Banis, and personal spiritual goal tracking without requiring an active internet connection.

### **1.2 Core Pillars**
* **100% Offline Independence**: All primary searches, scripture viewing, and progress tracking run locally against indexed SQLite databases on the device.
* **Instant Search Performance (< 20ms)**: Combined indexed lookups, character normalization, and rank-prioritization ensure real-time search results.
* **Authoritative Dataset Alignment**: Aligned with the open-source Gurbani dataset provided by the **BaniDB Team & Khalis Foundation**. Vishrams of Sri Dasam Granth and Bhai Gurdas Ji's Vaaran (which BaniDB hardly has) come from the open **Shabad OS** database, only where BaniDB has none (`bin/add_vishrams.dart`).
* **Respectful Recitation**: Full support for Vishrams (colored pause markers, also in the Hindi transliteration; Sri Guru Granth Sahib Ji, Sri Dasam Granth and Bhai Gurdas Ji's Vaaran in the offline databases), Larivaar (continuous script), Multi-Maryada version filtering, and A-Z bold text formatting. Read in Gurmukhi, Hindi or English transliteration (the Gurmukhi Tukk can be switched off); pinch to zoom changes all visible texts together.
* **Clean Material 3 UX**: Adaptive layouts for mobile and tablet, built-in custom 35-Akhar Gurmukhi keyboard, and bilingual support.

---

## 2. Onboarding Roadmap

If you are a new entry-level developer or AI agent starting on this project, follow this exact reading and code inspection sequence to master the entire system in minimum time:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                       ONBOARDING READING SEQUENCE                           │
├─────────────────────────────────────────────────────────────────────────────┤
│ 1. Read docs/AI_HANDOVER.md       ──► High-Level Architecture & Mission     │
│ 2. Read docs/APP_FLOW_GUIDE.md    ──► Feature-by-Feature Flow Textbook        │
│ 3. Read docs/PROJECT_MAP.md       ──► Complete File & Directory Directory     │
│ 4. Read docs/flows/               ──► Specific Deep Dives (Search, Keyboard,  │
│                                       Banis, SGGS 1430 Angs, Tracker)       │
│ 5. Inspect lib/core/database/     ──► SQLite Driver & Schema Files          │
│ 6. Inspect lib/features/          ──► Feature Providers & UI Screens        │
└─────────────────────────────────────────────────────────────────────────────┘
```

### **Step 1: Read High-Level Architecture (`docs/AI_HANDOVER.md`)**
Start by reading **[docs/AI_HANDOVER.md](docs/AI_HANDOVER.md)**. It provides a master-level technical summary of the project mission, tech stack, 3-database architecture, state management providers, custom gesture system, and release automation scripts.

### **Step 2: Read Feature Flow Textbook (`docs/APP_FLOW_GUIDE.md`)**
Read **[docs/APP_FLOW_GUIDE.md](docs/APP_FLOW_GUIDE.md)**. It acts as an entry-level textbook explaining how data flows from user keypresses $\rightarrow$ SQLite queries $\rightarrow$ Riverpod state providers $\rightarrow$ UI rendering across all 4 app tabs.

### **Step 3: Consult File Directory Map (`docs/PROJECT_MAP.md`)**
Use **[docs/PROJECT_MAP.md](docs/PROJECT_MAP.md)** whenever you need to locate the exact file for any feature, screen, provider, or database schema.

### **Step 4: Read Flow-Specific Deep Dives in `docs/flows/`**
* **[docs/flows/shabad/search.md](docs/flows/shabad/search.md)**: Search query pipeline, character normalization (`GurmukhiProcessor`), and rank prioritization.
* **[docs/flows/shabad/keyboard.md](docs/flows/shabad/keyboard.md)**: In-app custom 35-Akhar Gurmukhi keyboard (5-key x 7-row Varg layout) & English layout.
* **[docs/flows/nitnem/reading.md](docs/flows/nitnem/reading.md)**: Multi-Maryada version filtering, Vishrams, Larivaar, Jaap Sahib paragraph view.
* **[docs/flows/nitnem/bani_navigation.md](docs/flows/nitnem/bani_navigation.md)**: "Jump to" any section/Pauri in every Bani (Sukhmani 24 Ashtapadis, Asa di Vaar Chant 1–24).
* **[docs/flows/shabad/prakaran.md](docs/flows/shabad/prakaran.md)**: Prakarans (folders) and the Collections: edit the JSON, publish with `./tool/upload_db.sh 8`.
* **[docs/flows/nitnem/sggs_navigator.md](docs/flows/nitnem/sggs_navigator.md)**: Full 1430 Ang Sri Guru Granth Sahib Ji reader with Ang navigator and "Go to Ang" dialog.
* **[docs/flows/tracker/logging.md](docs/flows/tracker/logging.md)** & **[docs/flows/tracker/analytics.md](docs/flows/tracker/analytics.md)**: Progress logging modal & live status analytics engine.
* **[docs/flows/hukamnama/hukamnama.md](docs/flows/hukamnama/hukamnama.md)**: Daily Hukamnama of Sri Harmandir Sahib (BaniDB), last 30 days offline.
* **[docs/flows/calendar/nanakshahi_calendar.md](docs/flows/calendar/nanakshahi_calendar.md)**: Nanakshahi calendar (SGPC Jantri), Gurpurab reminders, yearly update.
* **[docs/flows/app/tab_bar.md](docs/flows/app/tab_bar.md)**: Tab order (one-time reset), scrolling bottom bar, edge arrows, first-start slide hint.
* **[docs/flows/app/db_download.md](docs/flows/app/db_download.md)**: First database download: checks, pause/continue in the background, damaged files removed.
* **[docs/flows/app/backup_restore.md](docs/flows/app/backup_restore.md)**: Backup & Restore: Export / Import file (About) and Android's own Google Drive backup (only the user's data).
* **[docs/flows/shabad/gurbani_visibility.md](docs/flows/shabad/gurbani_visibility.md)**: Gurmukhi Tukk switch, pinch for all visible texts, Vishrams in the Hindi transliteration.
* **[docs/flows/app/big_text_layout.md](docs/flows/app/big_text_layout.md)**: Large system text: buttons go below their text, text sizes never change.
* **[docs/flows/shabad/voice_search_web.md](docs/flows/shabad/voice_search_web.md)**: Website voice search (own Web Speech code, the app's matcher from a ~3 MB file).
* **[docs/flows/shabad/voice_search_apple.md](docs/flows/shabad/voice_search_apple.md)**: iPhone / iPad / Mac app voice search with Apple's on-device Punjabi recognizer (iOS / macOS 26+), Whisper and the Hindi fallback.
* **[docs/flows/app/seo_pages.md](docs/flows/app/seo_pages.md)**: Website pages for search engines (one page per Bani, sitemap, Google Search Console steps).

### **Step 5: Inspect Core Database Files in `lib/core/database/`**
* `lib/core/database/local_database.dart` (Drift ORM setup & SQLite driver)
* `lib/core/database/schema/metadata_schema.dart` (`app_metadata` key-value table)
* `lib/core/database/schema/production_schema.dart` (`verses` table schema)
* `lib/core/database/schema/tracker_schema.dart` (`trackers`, `tracker_logs`, `prakarans`, `prakaran_items`, `search_history`)

### **Step 6: Inspect Feature Providers & UI Code in `lib/features/`**
* `lib/features/search/` (Search engine, `GurmukhiProcessor`, `SqlitePunjabiSearchRepository`, `ShabadScreen`)
* `lib/features/search/bani/` (`BaniScreen`, `BaniSettingsDialog`, `BaniParagraphView`)
* `lib/features/tracker/` (`TrackerListScreen`, `ProgressUpdateModal`, `TrackerViewModel`)
* `lib/features/prakaran/` (`PrakaranListScreen`, `PrakaranRepository`)
* `lib/features/about/` (`AboutPage`)

---

## 3. Running and Building

### **3.1 Prerequisites**
Ensure you have the following installed on your development machine:
* **Flutter SDK**: Version 3.29.x or higher (`flutter --version`)
* **Dart SDK**: Version 3.x (bundled with Flutter)
* **Android Studio & SDK**: For building Android APKs and App Bundles
* **Xcode & CocoaPods**: For iOS development (macOS only)
* **Firebase CLI**: For deploying Web App (`npm install -g firebase-tools`)

---

### **3.2 Development & Local Execution Commands**

#### **Clean & Fetch Dependencies**:
```bash
flutter clean
flutter pub get
```

#### **Code Analysis & Linting**:
Run the built-in static analysis tool before every commit to ensure **0 errors and 0 warnings**:
```bash
flutter analyze
```

#### **Run on Connected Mobile Device / Emulator**:
```bash
flutter run
```

#### **Run on Web (Google Chrome)**:
```bash
flutter run -d chrome
```

#### **Run on Specific Android Device / Emulator**:
```bash
flutter devices
flutter run -d <device_id>
```

#### **Run in Release Mode**:
```bash
flutter run --release
```

---

### **3.3 Interactive Build & Release Scripts (`menu.sh` & `menu.ps1`)**

The repository includes an interactive command-line build menu for automated building and deployment.

#### **On macOS / Linux**:
```bash
chmod +x menu.sh
./menu.sh
```

#### **On Windows (PowerShell)**:
```powershell
.\menu.ps1
```

#### **Build Menu Options**:
1. **Clean & Fetch Dependencies**: Runs `flutter clean` & `flutter pub get`.
2. **Build Shareable Android Release APK**: Generates `build/app/outputs/flutter-apk/app-release.apk`.
3. **Build Web & Deploy to Firebase Hosting**: Runs `flutter build web`, `dart run bin/build_seo_pages.dart build/web` (Bani pages, `robots.txt`, `sitemap.xml` for search engines) & `firebase deploy --only hosting`.
4. **Build Play Store App Bundle**: Generates `build/app/outputs/bundle/release/app-release.aab`.
5. **Exit**.

> [!NOTE]
> **Auto-Increment Confirmation**: The build script asks `Increment version code? [y/N]` before modifying `pubspec.yaml`. When building both an APK (Step 2) and an App Bundle (Step 4) for the same release, press **Enter** / `N` on Step 4 so both files share the exact same version code!

---

### **3.4 Other Useful Development Commands**

#### **Regenerate Native Launcher Icons**:
Updates Android and iOS launcher icons from `assets/icons/icon.png`:
```bash
dart run flutter_launcher_icons
```

#### **Deploy Web App to Firebase Hosting**:
```bash
flutter build web
dart run bin/build_seo_pages.dart build/web   # Bani pages + robots.txt + sitemap.xml (search engines)
firebase deploy --only hosting
```

---

## 4. Repository Reference

```
gurbani_voice_search/
├── menu.sh                              # macOS/Linux interactive build & deploy script
├── menu.ps1                             # Windows PowerShell interactive build & deploy script
├── pubspec.yaml                         # App dependencies, assets, and font declarations
├── analysis_options.yaml                # Flutter static analysis rules
├── README.md                            # Master Onboarding, Architecture & Developer Guide
│
├── assets/
│   ├── database/
│   │   ├── shabads_offline.sqlite       # Main scripture database (89 MB - ~136,561 verses)
│   │   └── nitnem_offline.sqlite        # Nitnem liturgy database (18 MB - ~25,697 verses)
│   ├── fonts/
│   │   ├── MuktaGurmukhi-Regular.ttf    # Bundled Gurmukhi font
│   │   └── MuktaGurmukhi-Bold.ttf       # Bundled Gurmukhi bold font
│   └── icons/
│       └── icon.png                     # Master native app launcher icon
│
├── bin/
│   ├── sync_banis.dart                  # Utility script for Nitnem database sync
│   └── sync_shabads.dart                # Utility script for Shabad database sync
│
├── docs/
│   ├── AI_HANDOVER.md                   # Master Knowledge Transfer Guide
│   ├── APP_FLOW_GUIDE.md                # Feature-by-Feature Flow Textbook
│   ├── PROJECT_MAP.md                   # File & Directory Directory
│   ├── DATA_REDUNDANCY_ANALYSIS.md      # Database structure analysis
│   ├── NITNEM_TRACKER_ARCHITECTURE.md   # Tracker analytics architecture
│   ├── PLAY_STORE_DESCRIPTION.md        # Play Store listing text & keywords
│   └── flows/
│       ├── shabad/                      # Search, Keyboard, & Prakaran guides
│       ├── nitnem/                      # Banis, Sukhmani, & SGGS reader guides
│       └── tracker/                     # Progress logging & analytics guides
│
└── lib/
    ├── main.dart                        # App entry point & database initialization
    ├── app/
    │   ├── router/app_router.dart       # GoRouter routes setup
    │   ├── shell/app_shell.dart         # 6 tabs (Search, Banis, Tracker, Calendar, Hukamnama, About), reorderable, scrolling bar
    │   └── theme/app_theme.dart         # Light/Dark themes & MuktaGurmukhi font config
    │
    ├── core/
    │   ├── constants/app_constants.dart # Global constants & download URLs
    │   ├── database/
    │   │   ├── local_database.dart      # Drift ORM & SQLite manager
    │   │   ├── database_download_notifier.dart
    │   │   └── schema/                  # Metadata, Production, and Tracker SQL schemas
    │   └── di/core_providers.dart       # Riverpod global dependency injection
    │
    └── features/
        ├── search/                      # Shabad Search & Reading Engine
        │   ├── presentation/            # SearchScreen, ShabadScreen, CustomKeyboard
        │   ├── data/                    # SqlitePunjabiSearchRepository, LocalSearchDataSource
        │   └── domain/                  # GurmukhiProcessor, VishramService, models
        ├── bani/                        # Nitnem Banis & SGGS 1430 Ang Reader
        ├── tracker/                     # Nitnem Tracker & Goal Progress Analytics
        ├── prakaran/                    # Custom Shabad Folders
        ├── about/                       # AboutPage & Feature Walkthrough
        └── settings/                    # DisplaySettings & Persistent Notifiers
```

---

## 5. Offline Databases

Gurbani Sagar operates with **three isolated SQLite databases**:

1. **`shabads_offline.sqlite` (89 MB)**:
   Contains ~136,561 verses across Sri Guru Granth Sahib Ji (Ang 1–1430), Dasam Granth, Vaaran Bhai Gurdas Ji, and Amrit Keertan. Indexed on `initials_pa`, `shabad_id`, and `ang`.

2. **`nitnem_offline.sqlite` (18 MB)**:
   Contains ~25,697 structured verses for all daily Nitnem Banis (`bani_verses` table) with Multi-Maryada flags (`exists_sgpc`, `exists_taksal`, `exists_budha_dal`, `exists_medium`).

3. **`user_tracker.sqlite`**:
   Managed via Drift ORM. Stores user tracker goals (`trackers`), daily progress entries (`tracker_logs`), custom folders (`prakarans`, `prakaran_items`), search history (`search_history`), and app settings (`app_metadata`).

---

## 6. Feature Flows

* **Shabad Search & Custom Keyboard**: Gurmukhi first-letter search, English phonetic search, middle-of-line search, custom in-app 35-Akhar 5-key-per-row Gurmukhi & English keyboard, search history, `GurmukhiProcessor`, `SqlitePunjabiSearchRepository`, search query builder, and search response processor.
* **Nitnem Banis, Sukhmani Sahib & SGGS 1430 Angs**: Drag-and-drop Maryada reordering, "Jump to" list in every Bani (sections and Pauris from the Nitnem DB; Sukhmani Sahib 24 Ashtapadis with dark blue Saloks and position memory; Asa di Vaar Chant 1–24), full 1430 Ang Sri Guru Granth Sahib Ji reader with Ang turning arrows and "Go to Ang" page jump dialog, and Multi-Maryada version filtering (SGPC default, Damdami Taksal, Budha Dal, Medium).
* **Nitnem Tracker & Spiritual Analytics**: Goal templates (Mool Mantar, Simran, Bani Count, Sehaj Path), tracking units (Raw, Maalas x108, Angs), fixed vs "No End Date" (infinite) tracking, past date logging, progress update modal, live analytics (progress bars, daily averages, expected daily targets, ahead/behind status), editing & swiping to delete logs/goals.
* **Prakaran Custom Folders & Collections**: Two tabs (Collections = predefined, My Prakarans), sub-folders at any depth, rename/delete/reorder, deep-linked verse highlighting. Collections (Prakash Purab, Gurta Gaddi, Joti Jot, Shaheedi Purab, Festivals, Bhagto Ke Dihaare, Life Events, Sangrand, Themes) live in `assets/prakarans/predefined_prakarans.json` and are published with `./tool/upload_db.sh 8`.
* **Hukamnama & Calendar tabs**: daily Hukamnama of Sri Harmandir Sahib (any day back to 2002, last 30 days offline); Nanakshahi calendar from the SGPC Jantri with both dates and optional Gurpurab reminders.
* **Website** (`https://gurbani-voice-searcher.web.app`): the same app on the web; voice search in Chrome, Edge and Safari with the app's matcher (`docs/flows/shabad/voice_search_web.md`); plain pages for search engines, one per Bani in the app's look (`/banis/…`, `docs/flows/app/seo_pages.md`).
* **Main tabs**: press and hold to reorder; with 6 tabs on a phone the bar scrolls sideways (edge arrows, one-time slide hint). Large system text: buttons move below their text (`lib/core/widgets/big_text_layout.dart`).
* **Apple voice search (app)**: on iOS / macOS 26+ the mic uses Apple's own Punjabi recognizer on the device (Apple downloads its model once); older versions use Whisper (if downloaded) or Apple's Hindi recognizer converted to Gurmukhi (`docs/flows/shabad/voice_search_apple.md`).
* **About Section & Settings**: a "Settings" card at the top of About (and the gear icon, top right) opens the Settings screen (Text Weight, Night Mode, Daily Path Reminders, Offline Voice Search, Gurbani databases, Backup & Restore; `docs/flows/app/settings.md`). Day/Night Mode theme toggle, Bold Text Mode switch, bundled Gurmukhi font family (`MuktaGurmukhi`), app-wide font scaling, interactive bilingual (EN/ਪੰਜਾਬੀ) feature walkthrough accordion, Web App & Apple iPhone (iOS) PWA Add-to-Home-Screen guide (`https://gurbani-voice-searcher.web.app`), and feedback email launcher (`hempreetsingh001@gmail.com`).

---

## 7. Audit Report

A thorough repository audit confirmed the following:
* **Empty Directories**: All empty directories across `lib/`, `test/`, and `docs/` have been completely purged.
* **Unused Assets**: Obsolete assets (like `main_icon.jpeg` and empty `assets/models/`) have been removed.
* **Active Codebase**: 100% of files in `lib/` are actively imported, used, and verified error-free (`flutter analyze` passes with **0 errors and 0 warnings**).

**Waheguru Ji Ka Khalsa, Waheguru Ji Ki Fateh Ji!**
