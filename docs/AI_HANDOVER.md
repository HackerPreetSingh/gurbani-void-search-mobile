# Master Knowledge Transfer (KT) & Architecture Guide: Gurbani Sagar

> Latest state and pending work: `docs/HANDOVER_2026-12-29.md`. Prompt to start a new session:
> `docs/HANDOVER_PROMPT.md`.

Welcome to **Gurbani Sagar** (`com.gurbani.search`). This document is the authoritative, comprehensive Knowledge Transfer (KT) guide for developers and AI engineering agents taking over, maintaining, or expanding this application.

---

## 1. Executive Summary & Core Mission

### **1.1 Purpose**
**Gurbani Sagar** is a high-performance, offline-first Gurbani search engine, liturgical reading suite, and spiritual progress tracker built using **Flutter** and **Riverpod**. It provides instant, zero-lag access to Sri Guru Granth Sahib Ji, Dasam Granth, Vaaran Bhai Gurdas Ji, Nitnem Banis, and personal spiritual goal tracking without requiring an active internet connection.

### **1.2 Core Architectural Principles**
* **100% Offline Independence**: All primary searches, scripture viewing, and progress tracking run locally against indexed SQLite databases on the device.
* **Instant Search Performance (< 20ms)**: Combined indexed lookups, character normalization, and rank-prioritization ensure real-time search results.
* **Authoritative Dataset Alignment**: Aligned with the open-source Gurbani dataset provided by the **BaniDB Team & Khalis Foundation**.
* **Respectful Recitation**: Full support for Vishrams (colored pause markers), Larivaar (continuous script), Multi-Maryada version filtering, and A-Z bold text formatting.
* **Clean Material 3 UX**: Adaptive layouts for mobile and tablet, built-in custom 35-Akhar Gurmukhi keyboard, and bilingual support.

---

## 2. Technical Stack & Dependencies

| Layer | Component / Library | Purpose |
| :--- | :--- | :--- |
| **Framework** | Flutter 3.29.x / Dart 3.x | Cross-platform UI engine for Android, iOS, Web, macOS, Windows, Linux. |
| **State Management** | `flutter_riverpod` (v3.x) | Reactive state management (`NotifierProvider`, `FutureProvider`, `FamilyProvider`). |
| **Persistence** | `sqlite3`, `drift`, `drift_flutter` | High-speed SQLite database engine and type-safe Drift ORM wrappers. |
| **Navigation** | `go_router` (v17.x) | Declarative routing with persistent 5-tab `AppShell` (`Search`, `Banis`, `Hukamnama`, `Tracker`, `About`; the user can press, hold and drag tabs to reorder, `lib/app/shell/tab_order.dart`). |
| **Screen Power** | `wakelock_plus` (v1.7) | Prevents screen dimming/timeout during Gurbani reading and Sehaj Path. |
| **Voice Search** | `speech_to_text` (v7.x) | Mic button in Shabad search bar; transcript → word initials → indexed search. See `docs/flows/shabad/voice_search_plan.md` §3. |
| **Deep Links / Web**| `url_launcher` (v6.x) | External browser launching with Android 11+ Package Visibility (`<queries>`). |
| **Typography** | `MuktaGurmukhi` | Bundled open-source Gurmukhi font family (`Regular` & `Bold`) in `assets/fonts/`. |
| **Icons & Assets** | `flutter_launcher_icons` | Automated native Android & iOS launcher icon generation from `assets/icons/icon.png`. |

---

## 3. Database Architecture & Schema Deep Dive

Gurbani Sagar utilizes **three isolated SQLite databases** stored on the device:

```
                          ┌────────────────────────────────────────┐
                          │         LOCAL DEVICE STORAGE           │
                          └───────────────────┬────────────────────┘
                                              │
        ┌─────────────────────────────────────┼─────────────────────────────────────┐
        ▼                                     ▼                                     ▼
┌───────────────────────────────┐   ┌───────────────────────────────┐   ┌───────────────────────────────┐
│     shabads_offline.sqlite    │   │     nitnem_offline.sqlite     │   │      user_tracker.sqlite      │
│  (89 MB - ~136,561 Verses)    │   │  (18 MB - ~25,697 Verses)     │   │  (User Data & App Metadata)   │
└───────────────────────────────┘   └───────────────────────────────┘   └───────────────────────────────┘
```

### **3.1 `shabads_offline.sqlite` (Shabad Search & SGGS 1430 Angs)**
Location in app sandbox: `getApplicationDocumentsDirectory() / shabads_offline.sqlite`
Main Table: **`verses`** (Contains all lines of Sri Guru Granth Sahib Ji, Dasam Granth, Vaaran Bhai Gurdas Ji)

* **Table Schema (`verses`)**:
  * `id` (`INTEGER PRIMARY KEY`): Unique verse ID.
  * `shabad_id` (`INTEGER`): ID grouping all verses belonging to a single Shabad.
  * `verse_order` (`INTEGER`): Line number within the Shabad.
  * `gurmukhi` (`TEXT`): Gurmukhi scripture text.
  * `transliteration` (`TEXT`): Roman/English transliteration.
  * `translation` (`TEXT`): English translation.
  * `first_letter_str` (`TEXT`): ASCII numeric code encoding of first letters (e.g. `,107,107,100,112,105,110`).
  * `initials_pa` (`TEXT`): Clean bare Punjabi first letters without Matras/Dandas (e.g. `ਮਰਤੲਦ`, `ਕਕਦਪੲਨਸਪ`).
  * `initials_en` (`TEXT`): Lowercase English first letters (e.g. `kkdpinsp`).
  * `source_id` (`TEXT`): Scripture source (`G` = SGGS, `D` = Dasam Granth, `V` = Vaaran Bhai Gurdas, `B` = Bani, `A` = Amrit Keertan).
  * `raag_id` (`INTEGER`): Raga ID.
  * `writer_id` (`INTEGER`): Composer/Writer ID.
  * `ang` (`INTEGER`): Page/Ang number (1 to 1430 for SGGS).
  * `visraams` (`TEXT`): JSON string of pause markers (e.g. `[{"p": 2, "t": "v"}]`).

* **Indexes**:
  * `idx_verses_initials_pa`: Fast indexing on `initials_pa`.
  * `idx_verses_shabad_id`: Instant grouping for full Shabad retrieval.
  * `idx_verses_ang`: Fast lookup for SGGS Ang pagination.

---

### **3.2 `nitnem_offline.sqlite` (Nitnem Liturgy & Banis)**
Main Table: **`bani_verses`** (Contains structured verses for all Nitnem Banis)

* **Table Schema (`bani_verses`)**:
  * `id` (`INTEGER PRIMARY KEY`): Unique ID.
  * `bani_id` (`INTEGER`): Bani ID (e.g. `1` = Japji Sahib, `31` = Sukhmani Sahib).
  * `verse_order` (`INTEGER`): Order of verse in Bani.
  * `header` (`INTEGER`): Header level (`0` = Body verse, `1` = Heading, `2` = Subheading).
  * `paragraph` (`INTEGER`): Stanza/Paragraph group ID (used for Jaap Sahib paragraph view).
  * `exists_sgpc` (`INTEGER`): `1` if verse exists in SGPC / Darbar Sahib Maryada.
  * `exists_taksal` (`INTEGER`): `1` if verse exists in Damdami Taksal Maryada.
  * `exists_budha_dal` (`INTEGER`): `1` if verse exists in Shiromani Panth Akali Budha Dal Maryada.
  * `exists_medium` (`INTEGER`): `1` if verse exists in Medium Maryada.
  * `gurmukhi`, `transliteration`, `translation`, `visraams`: Text & pause attributes.

---

### **3.3 `user_tracker.sqlite` (User Data, Prakarans & Metadata)**
Managed by Drift ORM (`LocalDatabase` in `lib/core/database/local_database.dart`).

* **Table `app_metadata`**: Key-value pairs for persistent settings:
  * `display_settings_shabad`: JSON for Shabad reading preferences.
  * `display_settings_bani`: JSON for Bani reading preferences.
  * `is_bold_text_enabled`: `'true'` or `'false'`.
  * `app_theme_mode`: `'light'` or `'dark'`.
  * `sukhmani_ashtapadi_index`: Integer string (`'0'` to `'23'`) storing last read Ashtapadi position.
  * `nitnem_banis_order`: JSON array storing custom drag-and-drop Bani routine order.

* **Tables `prakarans` & `prakaran_items`**: Custom Shabad folders created by the user.
* **Tables `trackers` & `tracker_logs`**: Goal trackers (Mool Mantar, Simran, Bani counts, Sehaj Path) and daily progress log entries.
* **Table `search_history`**: Cached search queries for 1-tap reloading.

---

## 4. Feature Flow #1: Search Engine Architecture

### **4.1 Query Execution Pipeline**
The search engine is implemented in `SqlitePunjabiSearchRepository` (`lib/features/search/data/sqlite_punjabi_search_repository.dart`). It uses a combined multi-index search pipeline:

```
User Search Input (e.g. "ਕਕਦਪੲਨ" or "kkdpen")
  │
  ├──► IF Punjabi Query (!isRoman):
  │      1. Extract Clean Gurmukhi Query: paQuery = GurmukhiProcessor.extractPunjabiInitials(raw) -> "ਕਕਦਪੲਨ"
  │      2. Query initials_pa LIKE 'paQuery%' (Prefix Match -> RANK #1 TOP SPOT)
  │      3. Query initials_pa LIKE '%paQuery%' (Substring Match -> RANK #2)
  │      4. Query first_letter_str ASCII codes (Fallback)
  │
  └──► IF English Query (isRoman):
         1. Generate Phonetic Variations: ["kkdpen", "kkdpin", ...]
         2. Combined Prefix Query: WHERE (initials_en LIKE 'kkdpen%' OR initials_en LIKE 'kkdpin%') -> RANK #1 TOP SPOT
         3. Combined Substring Query: WHERE (initials_en LIKE '%kkdpen%' OR initials_en LIKE '%kkdpin%')
         4. Query first_letter_str ASCII codes (Fallback)
  │
  ▼
Deduplicate Rows by Verse ID (`id`), Preserve Rank Priority (#1 Prefix Matches Top), Return Results < 20ms
```

### **4.2 Gurmukhi Normalization (`GurmukhiProcessor`)**
`GurmukhiProcessor` (`lib/features/search/domain/services/gurmukhi_processor.dart`) handles character cleaning:

* **Stripping Matras & Diacritics**: Uses `cleanWord.runes.first` to extract the base 35-Akhar consonant while stripping all combining Matras (`ਿ`, `ੀ`, `ੁ`, `ੂ`, `ੇ`, `ੈ`, `ੋ`, `ੌ`, `ੰ`, `ੱ`, `ਂ`) and Dandas (`॥`).
* **Independent Vowel Bearer Equivalence (`cleanGurmukhiRune`)**:
  * **`ੲ` Family**: `ਏ` (0x0A0F), `ਇ` (0x0A07), `ਈ` (0x0A08) $\rightarrow$ **`ੲ`** (U+0A72)
  * **`ੳ` Family**: `ਓ` (0x0A13), `ਉ` (0x0A09), `ਊ` (0x0A0A) $\rightarrow$ **`ੳ`** (U+0A73)
  * **`ਅ` Family**: `ਆ` (0x0A06), `ਐ` (0x0A10), `ਔ` (0x0A14) $\rightarrow$ **`ਅ`** (U+0A05)
* **Pairin Bindi (Nukta) Normalization**:
  * `ਖ਼` $\rightarrow$ **`ਖ`**, `ਗ਼` $\rightarrow$ **`ਗ`**, `ਜ਼` $\rightarrow$ **`ਜ`**, `ਫ਼` $\rightarrow$ **`ਫ`**, `ਲ਼` $\rightarrow$ **`ਲ`**.

### **4.3 Custom In-App Keyboard (`CustomKeyboard`)**
Located in `lib/features/search/presentation/widgets/custom_keyboard.dart`:
* **Punjabi Layout**:
  * Organized into 7 traditional Gurmukhi Vargs with **5 spacious keys per row**:
    * Row 1 (ੳ-varg): `ੳ`, `ਅ`, `ੲ`, `ਸ`, `ਹ`
    * Row 2 (ਕ-varg): `ਕ`, `ਖ`, `ਗ`, `ਘ`, `ਙ`
    * Row 3 (ਚ-varg): `ਚ`, `ਛ`, `ਜ`, `ਝ`, `ਞ`
    * Row 4 (ਟ-varg): `ਟ`, `ਠ`, `ਡ`, `ਢ`, `ਣ`
    * Row 5 (ਤ-varg): `ਤ`, `ਥ`, `ਦ`, `ਧ`, `ਨ`
    * Row 6 (ਪ-varg): `ਪ`, `ਫ`, `ਬ`, `ਭ`, `ਮ`
    * Row 7 (ਅੰਤਿਮ varg): `ਯ`, `ਰ`, `ਲ`, `ਵ`, `ੜ`
  * Compact vertical padding (`vertical: 4`) and `20pt` font size keeps total keyboard height compact.
* **English Layout**: 3 QWERTY rows with `25pt` font size.
* **Bottom Bar**: Minimize 🔽 (Left), Spacebar ␣ (Center), Dustbin/Clear 🗑️ (Next to Spacebar), Backspace ⌫ (Far Right).
* **Keyboard Re-open**: Tapping the search text box automatically re-opens the custom keyboard if closed.

---

## 5. Feature Flow #2: Nitnem & Banis Suite

### **5.1 Drag-and-Drop Routine Reordering**
Implemented in `NitnemScreen` (`lib/features/search/presentation/nitnem_screen.dart`):
* Uses `ReorderableListView` wrapping Bani cards.
* Reordering updates `banisListProvider`, which serializes the custom order to SQLite `app_metadata` (`nitnem_banis_order`).

### **5.2 Multi-Maryada Version Filtering**
Defined in `BaniMaryada` enum (`lib/features/settings/domain/models/display_settings.dart`):
* Options: **SGPC (Default / Darbar Sahib)**, **Damdami Taksal**, **Shiromani Panth Akali Budha Dal**, **Medium**.
* Selector: 1-tap dropdown in `BaniSettingsDialog`.
* Filtering: `BaniScreen` filters `rawVerses` dynamically using `existsSGPC`, `existsTaksal`, `existsBudhaDal`, `existsMedium`.

### **5.3 "Jump to" navigation in every Bani**
* One continuous list per Bani (`SuperSliverList`), titled with the Bani's name; the list icon opens "Jump to".
* `buildBaniOutline` (`lib/features/search/bani/domain/bani_outline.dart`) builds sections + Pauris from the Nitnem DB `header`/`paragraph` columns: Sukhmani Sahib = 24 Ashtapadis, Asa di Vaar = Chant 1–24 (BaniDB's ❁ rows), Jaap Sahib = Chhands, Vaars = Pauris with their Saloks.
* Sukhmani Sahib: Saloks in **Dark Blue**; reopens at the last Ashtapadi read (`app_metadata` key `sukhmani_ashtapadi_index`).
* The old page-per-Ashtapadi view (`_prepareSections`, arrows) was removed on 2026-12-18. Details: `docs/flows/nitnem/bani_navigation.md`.

### **5.4 Sri Guru Granth Sahib Ji 1430 Ang Reader**
Implemented in `SggsAngScreen` (`lib/features/search/shabad/presentation/sggs_ang_screen.dart`):
* In the Banis tab under Popular Banis (also on the web); opens at the last Ang read.
* Swipe left/right or the bottom arrows (`< Ang X / 1430 >`) for the next/previous Ang.
* Direct Ang Jump Dialog: Tapping the center Ang button opens a numeric keypad to type any Ang number (only 1 to 1430 accepted) and jump there instantly.
* Details: `docs/flows/nitnem/sggs_navigator.md`.

### **5.5 Daily Hukamnama tab**
Sri Harmandir Sahib (BaniDB), any day back to 2002, last 30 days kept offline in its own small file `hukamnama.json`; Shabads read from the offline DB. Details: `docs/flows/hukamnama/hukamnama.md`.

---

## 6. Feature Flow #3: Nitnem Tracker & Spiritual Analytics

Located in `lib/features/tracker/`:

* **Goal Templates**:
  * Mool Mantar Jaap, Waheguru Simran, Bani Count, Sehaj Path.
* **Tracking Units**: Raw Units, Maalas (1 Maala = 108 units), Angs.
* **Fixed vs Infinite Duration**: Set target completion dates or select "No End Date" (infinite daily tracking).
* **Progress Logging (`ProgressUpdateModal`)**: Log daily progress, select past calendar dates for back-logging, edit existing entries.
* **Live Analytics Engine (`TrackerViewModel`)**: Calculates progress percentage, daily averages, expected daily targets, and color-coded status badges (`Ahead`, `On Track`, `Behind`).
* **Swipe-to-Delete**: Swipe left on any goal card with confirmation dialog.

---

## 7. Feature Flow #4: About Section & App Controls

Implemented in `AboutPage` (`lib/features/about/presentation/about_page.dart`):

* **A-Z Bold Text Mode Switch**: `boldTextSettingsProvider` toggles `isBold` globally. Sets `FontWeight.w900` / `FontWeight.bold` across all app screens.
* **Day / Night Mode Switch**: `themeModeSettingsProvider` toggles `ThemeMode.light` and `ThemeMode.dark` instantly.
* **Bundled Gurmukhi Font**: Registered in `pubspec.yaml` (`assets/fonts/MuktaGurmukhi-Regular.ttf` & `MuktaGurmukhi-Bold.ttf`) and configured in `AppTheme`.
* **Bilingual Walkthrough Accordion**: Interactive EN / ਪੰਜਾਬੀ language toggle chip. Starts with all feature walkthrough items closed (`_expandedIndex = -1`) by default.
* **Web App & Apple iPhone (iOS) PWA Guide**: Direct link to `https://gurbani-voice-searcher.web.app` with Safari "Add to Home Screen" instructions.
* **Feedback Email Contact**: Direct email launcher button (`mailto:hempreetsingh001@gmail.com`) with copy-to-clipboard fallback.
* **Credits**: Attributes Gurbani dataset directly to **The BaniDB Team & Khalis Foundation**.

---

## 8. Custom Gesture System: `PinchToZoomWrapper`

Located in `lib/features/search/shared/presentation/widgets/pinch_to_zoom_wrapper.dart`:
* Wrapped around `ShabadScreen`, `BaniScreen`, and `SggsAngScreen`.
* Listens to 2-finger scale gestures (`ScaleUpdateDetails`).
* Calculates relative scale factor and updates `fontSizeGurmukhi` in `DisplaySettingsNotifier` smoothly without overflowing text containers.

---

## 9. Gurbani Recitation & Display Components

* **`VishramService` (`lib/features/search/domain/services/vishram_service.dart`)**:
  * **Main / Long Pauses** (`type == 'v'`): Highlighted in **Orange** (`Colors.deepOrange.shade800`).
  * **Short / Secondary Pauses** (`type == 'y'`): Highlighted in **Green** (`Colors.green.shade800`).
* **Larivaar Mode**: Toggles continuous script mode by stripping word spaces (`gurmukhi.replaceAll(' ', '')`).
* **`GurbaniVerseView`**: Renders Gurmukhi text, English transliteration, English translation, Punjabi Vishrams, Punjabi meanings, and Hindi text based on active `DisplaySettings`.
* **`BaniParagraphView`**: Word-level paragraph flow rendering for Jaap Sahib stanzas with full dark mode support.

---

## 10. Build & Release Automation Scripts

Located in project root: `menu.sh` (Linux/macOS) and `menu.ps1` (Windows).

### **Interactive Build Menu Options**:
1. **Clean & Fetch Dependencies**: Runs `flutter clean` & `flutter pub get`.
2. **Build Shareable Android Release APK**: Generates `build/app/outputs/flutter-apk/app-release.apk`.
3. **Build Web & Deploy to Firebase Hosting**: Runs `flutter build web` & `firebase deploy --only hosting`.
4. **Build Play Store App Bundle**: Generates `build/app/outputs/bundle/release/app-release.aab`.

### **Auto-Increment Confirmation**:
Prompts `Increment version code? [y/N]` before modifying `pubspec.yaml`, preventing accidental double version jumps when building both APK and App Bundle for the same release cycle.

---

## 11. Developer Extension & Maintenance Guide

### **11.1 How to Add a New Bani**
1. Add the Bani record to `nitnem_offline.sqlite` table `bani_verses` with a new `bani_id`.
2. Add the enum/entry in `lib/features/search/domain/models/bani.dart`.
3. Update `banisListProvider` in `lib/features/search/domain/providers/bani_providers.dart`.

### **11.2 How to Verify Codebase Before Committing**
Always execute the built-in analysis tool:
```bash
flutter analyze
```
Ensure **0 errors and 0 warnings** before committing changes.

---

**Waheguru Ji Ka Khalsa, Waheguru Ji Ki Fateh Ji!**
