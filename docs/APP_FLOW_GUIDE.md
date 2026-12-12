# Comprehensive App Flow & Beginner-Friendly Architecture Textbook

Welcome to the **Gurbani Sagar** (`com.gurbani.search`) App Flow & Architecture Textbook. This guide is written specifically for **entry-level developers, new team members, and AI engineering agents**. It breaks down every flow, widget, state provider, database query, and user interaction in simple, thorough, step-by-step detail.

---

## Table of Contents
* **Section 1**: [App Overview](#1-app-overview)
* **Section 2**: [State and Database Architecture](#2-state-and-database-architecture)
* **Section 3**: [Shabad Search Flow](#3-shabad-search-flow)
* **Section 4**: [Nitnem Banis Flow](#4-nitnem-banis-flow)
* **Section 5**: [Nitnem Tracker Flow](#5-nitnem-tracker-flow)
* **Section 6**: [Prakaran Folders Flow](#6-prakaran-folders-flow)
* **Section 7**: [About and Settings Flow](#7-about-and-settings-flow)
* **Section 8**: [Gesture System](#8-gesture-system)
* **Section 9**: [Release Scripts](#9-release-scripts)
* **Section 10**: [Developer Checklist](#10-developer-checklist)

---

## 1. App Overview

### **1.1 What is Gurbani Sagar?**
Gurbani Sagar is a cross-platform mobile and web application built with **Flutter 3.29** and **Riverpod 3.x**. It allows users to:
1. Search Shabads instantly across Sri Guru Granth Sahib Ji, Dasam Granth, and Vaaran Bhai Gurdas Ji.
2. Read daily Nitnem Banis with custom routine ordering, Sukhmani Sahib pagination, and full 1430 Ang Sri Guru Granth Sahib Ji scripture reading.
3. Track spiritual progress (Mool Mantar, Simran, Bani counts, Sehaj Path) with live analytics.
4. Organize Shabads into custom personal Prakaran folders.
5. Customize reading preferences (Bold text, Day/Night mode, Vishram colored pauses, Larivaar script, Multi-Maryada version filtering, and Pinch-to-Zoom text scaling).

### **1.2 100% Offline-First Design**
All core features run locally on the user's device using three pre-packaged or locally downloaded SQLite databases. No internet connection is required for searching, reading, or progress tracking.

---

## 2. State and Database Architecture

### **2.1 Riverpod State Management Made Simple**
The app uses **Riverpod (v3.x)** for reactive state management:
* **`ConsumerStatefulWidget` & `ConsumerWidget`**: Flutter widgets that listen to Riverpod providers.
* **`ref.watch(provider)`**: Listens to a provider and automatically rebuilds the widget whenever the state changes.
* **`ref.read(provider.notifier)`**: Accesses notifier methods to trigger actions (e.g., updating settings, saving a log, appending keyboard text) without rebuilding.

Key Providers in the App:
* `searchQueryProvider`: Holds the active search text entered by the user.
* `keyboardTypeProvider`: Toggles between `KeyboardType.punjabi` and `KeyboardType.english`.
* `customKeyboardVisibleProvider`: Controls whether the custom in-app keyboard is open (`true`) or closed (`false`).
* `boldTextSettingsProvider`: Toggles global A-Z bold text formatting.
* `themeModeSettingsProvider`: Toggles `ThemeMode.light` vs `ThemeMode.dark`.
* `banisListProvider`: Holds the ordered list of Nitnem Banis.

---

### **2.2 The Three Local SQLite Databases**

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          LOCAL DEVICE STORAGE                               │
└──────────────────────┬──────────────────────────────────────────────────────┘
                       │
         ┌─────────────┼─────────────────────────────┐
         ▼             ▼                             ▼
┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐
│ shabads_offline  │  │  nitnem_offline  │  │   user_tracker   │
│     (89 MB)      │  │     (18 MB)      │  │  (User Metadata) │
└────────┬─────────┘  └────────┬─────────┘  └────────┬─────────┘
         │                     │                     │
         ▼                     ▼                     ▼
   Verses & SGGS        Nitnem Liturgy         Trackers, Logs,
    Search Engine      & Bani Sequence       Folders & Settings
```

1. **`shabads_offline.sqlite` (89 MB, ~136,561 Verses)**:
   * Contains all verses of Sri Guru Granth Sahib Ji (Ang 1–1430), Dasam Granth, Vaaran Bhai Gurdas Ji, and Amrit Keertan.
   * Key columns in `verses` table: `id`, `shabad_id`, `verse_order`, `gurmukhi`, `transliteration`, `translation`, `first_letter_str`, `initials_pa`, `initials_en`, `ang`, `visraams`.
   * Indexed on `initials_pa`, `shabad_id`, and `ang` for millisecond-fast local lookups.

2. **`nitnem_offline.sqlite` (18 MB, ~25,697 Verses)**:
   * Contains structured verses for all daily Nitnem Banis (`bani_verses` table).
   * Key columns: `bani_id`, `verse_order`, `header`, `paragraph`, `exists_sgpc`, `exists_taksal`, `exists_budha_dal`, `exists_medium`, `gurmukhi`, `visraams`.

3. **`user_tracker.sqlite` (User Data & Settings)**:
   * Managed via Drift ORM (`LocalDatabase` in `lib/core/database/local_database.dart`).
   * Table `app_metadata`: Key-value storage for settings (`display_settings_shabad`, `display_settings_bani`, `is_bold_text_enabled`, `app_theme_mode`, `sukhmani_ashtapadi_index`, `nitnem_banis_order`).
   * Tables `prakarans` & `prakaran_items`: Custom Shabad folders.
   * Tables `trackers` & `tracker_logs`: Spiritual goal tracking records.
   * Table `search_history`: Search query history.

---

## 3. Shabad Search Flow

### **3.1 Step-by-Step Search Flow**

```
1. User taps Search Tab -> SearchScreen (search_screen.dart) renders search bar.
2. System keyboard is blocked (readOnly: true, showCursor: true). Custom Keyboard opens.
3. User taps keys on Custom Keyboard (custom_keyboard.dart).
   └─► Appends letter to searchQueryProvider.
4. SqlitePunjabiSearchRepository receives query and executes combined search:
   ├── A. Gurmukhi First-Letter Search: initials_pa LIKE 'paQuery%' (Rank #1 Top Spot)
   ├── B. Substring Search: initials_pa LIKE '%paQuery%'
   └── C. Phonetic English Search: initials_en LIKE 'v%' (with variations like 'e' <-> 'i')
5. Results are deduplicated by Verse ID (id) and rendered in a ListView.
6. Tapping a result opens ShabadScreen (shabad_screen.dart) showing the full Shabad.
```

---

### **3.2 Custom Keyboard Architecture (`custom_keyboard.dart`)**

To prevent system keyboard bugs and ensure uniform Gurmukhi input across all Android & iOS devices:
* **System Keyboard Disabled**: `SearchScreen` text field sets `readOnly: true`, `showCursor: true`, and `enableInteractiveSelection: true`.
* **Punjabi Layout**:
  * Organized into 7 traditional Gurmukhi Vargs with **5 spacious keys per row**:
    * Row 1 (ੳ-Varg): `ੳ`, `ਅ`, `ੲ`, `ਸ`, `ਹ`
    * Row 2 (ਕ-Varg): `ਕ`, `ਖ`, `ਗ`, `ਘ`, `ਙ`
    * Row 3 (ਚ-Varg): `ਚ`, `ਛ`, `ਜ`, `ਝ`, `ਞ`
    * Row 4 (ਟ-Varg): `ਟ`, `ਠ`, `ਡ`, `ਢ`, `ਣ`
    * Row 5 (ਤ-Varg): `ਤ`, `ਥ`, `ਦ`, `ਧ`, `ਨ`
    * Row 6 (ਪ-Varg): `ਪ`, `ਫ`, `ਬ`, `ਭ`, `ਮ`
    * Row 7 (ਅੰਤਿਮ Varg): `ਯ`, `ਰ`, `ਲ`, `ਵ`, `ੜ`
  * Compact vertical padding (`vertical: 4`) and `20pt` font size keeps total height compact.
* **English Layout**: 3 QWERTY rows with `25pt` font size.
* **Bottom Bar**:
  * Minimize 🔽 (Left) $\rightarrow$ `setVisible(false)`
  * Spacebar ␣ (Center) $\rightarrow$ `append(' ')`
  * Dustbin / Clear All 🗑️ (Next to Spacebar) $\rightarrow$ `setQuery('')`
  * Backspace ⌫ (Far Right) $\rightarrow$ `delete()`

---

### **3.3 Character Normalization & Vowel Equivalence (`GurmukhiProcessor`)**

In `lib/features/search/domain/services/gurmukhi_processor.dart`:
* **Stripping Matras & Diacritics**: Uses `cleanWord.runes.first` to extract the base 35-Akhar consonant while stripping all combining Matras (`ਿ`, `ੀ`, `ੁ`, `ੂ`, `ੇ`, `ੈ`, `ੋ`, `ੌ`, `ੰ`, `ੱ`, `ਂ`) and Dandas (`॥`).
* **Independent Vowel Bearer Equivalence (`cleanGurmukhiRune`)**:
  * **`ੲ` Family**: `ਏ` (0x0A0F), `ਇ` (0x0A07), `ਈ` (0x0A08) $\rightarrow$ **`ੲ`** (U+0A72)
  * **`ੳ` Family**: `ਓ` (0x0A13), `ਉ` (0x0A09), `ਊ` (0x0A0A) $\rightarrow$ **`ੳ`** (U+0A73)
  * **`ਅ` Family**: `ਆ` (0x0A06), `ਐ` (0x0A10), `ਔ` (0x0A14) $\rightarrow$ **`ਅ`** (U+0A05)
* **Pairin Bindi (Nukta) Normalization**:
  * `ਖ਼` $\rightarrow$ **`ਖ`**, `ਗ਼` $\rightarrow$ **`ਗ`**, `ਜ਼` $\rightarrow$ **`ਜ`**, `ਫ਼` $\rightarrow$ **`ਫ`**, `ਲ਼` $\rightarrow$ **`ਲ`**.

This guarantees that searching **`ਮਰਤੲਦ`** or **`ਮਰਤਏਦ`** matches **`"ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕੁ ਦਾਨੁ ॥"`** instantly!

---

### **3.4 Reading Shabads (`shabad_screen.dart`)**

* **Display Settings Gear Dialog**: Toggles Punjabi meanings, English meanings, English Transliteration, Hindi text, Vishram colored pauses, and Larivaar continuous script.
* **Pinch-To-Zoom**: Wrapped in `PinchToZoomWrapper` for 2-finger scale gesture font sizing.
* **Prev / Next Shabad Navigation**: Floating bottom arrows jump directly to the previous or next Shabad in the scripture.
* **Save to Prakaran Folder**: Tap folder icon in the top-right bar to save the entire Shabad or the exact highlighted Tukk.

---

## 4. Nitnem Banis Flow

### **4.1 Nitnem Screen & Drag-and-Drop Reordering (`nitnem_screen.dart`)**

* **ReorderableListView**: Displays all daily Banis.
* **Drag-and-Drop**: Drag any Bani card up or down to match your personal daily Maryada.
* **Persistence**: Reordering calls `banisListProvider.notifier.reorder()`, which serializes the new list order into SQLite `app_metadata` (`nitnem_banis_order`).

---

### **4.2 Multi-Maryada Version Selector (`BaniSettingsDialog`)**

* **Options**: **SGPC (Default / Darbar Sahib)**, **Damdami Taksal**, **Shiromani Panth Akali Budha Dal**, **Medium**.
* **Filtering Logic**: In `BaniScreen`, verses are filtered dynamically using:
  * `existsSGPC`
  * `existsTaksal`
  * `existsBudhaDal`
  * `existsMedium`

---

### **4.3 Sukhmani Sahib 24-Ashtapadi Suite (`baniId == 31`)**

1. **24-Ashtapadi Pagination**: `_prepareSections()` splits Sukhmani Sahib into 24 distinct Ashtapadis.
2. **Salok Body Styling**: Salok body verses are styled in **Dark Blue** (`#0D47A1` in Light Mode, `Colors.lightBlueAccent` in Dark Mode).
3. **Position Memory**: Automatically restores and saves the last read Ashtapadi index (`0` to `23`) in SQLite `app_metadata` (`sukhmani_ashtapadi_index`).
4. **Ashtapadi Jump List Modal (`_showAshtapadiJumpDialog`)**:
   * Tapping the AppBar title (`Ashtapadi X ▾`) or bottom navigation pill button opens a clean 24-item list dialog.
   * Each item displays:
     * **Badge Number**: `1` through `24`
     * **Title**: `Ashtapadi X`
     * **First Line Subtitle**: Extracts the first line of the Ashtapadi body (e.g. `Ashtapadi 1 : ਆਦਿ ਗੁਰਏ ਨਮਹ ॥`, skipping header tokens like `"ਸਲੋਕੁ ॥"`).
   * Tapping any item jumps directly to that Ashtapadi and saves position.
5. **Scroll-Aware Auto-Hiding Navigation Bar**:
   * Wrapped in `NotificationListener<UserScrollNotification>`:
     * **Scroll DOWN**: Center `Ashtapadi X / 24` pill button smoothly fades out (`AnimatedOpacity` = `0.0`), leaving 100% uncluttered reading space.
     * **Scroll UP**: Center button fades back in (`1.0`).
   * The Previous (`<`) and Next (`>`) floating buttons stay permanently visible.

---

### **4.4 Full 1430 Ang Sri Guru Granth Sahib Ji Reader (`sggs_ang_screen.dart`)**

* Integrated into the Bani list immediately following Aasa Ki Var.
* Bottom navigation floating buttons (`< Ang X / 1430 >`).
* **Direct Ang Jump Dialog**: Tapping the center `Ang X / 1430` button opens a numeric keypad to type any Ang number (1 to 1430) and jump there instantly.

---

## 5. Nitnem Tracker Flow

Located in `lib/features/tracker/`:

### **5.1 Goal Creation & Templates**
* **Templates**: Mool Mantar Jaap, Waheguru Simran, Bani Count, Sehaj Path.
* **Tracking Units**:
  * Raw Units (counts)
  * Maalas (1 Maala = 108 units)
  * Angs (for Sehaj Path)
* **Duration**: Set a fixed target end date or select "No End Date" (infinite daily tracking).

---

### **5.2 Progress Update Modal (`ProgressUpdateModal`)**
* Enter daily count (or Maalas + Raw units).
* Select past calendar dates to back-log missed progress accurately.
* Edit or update existing log entries.

---

### **5.3 Live Analytics Engine (`TrackerAnalyticsService` / `TrackerViewModel`)**
Calculates real-time progress metrics for every tracker goal:
* **Progress Percentage**: $\frac{\text{Total Logged Units}}{\text{Target Goal Units}} \times 100\%$
* **Daily Average Pace**: $\frac{\text{Total Logged Units}}{\text{Days Elapsed since Start Date}}$
* **Required Daily Target**: $\frac{\text{Target Units} - \text{Total Logged}}{\text{Days Remaining until Deadline}}$
* **Color-Coded Status Badges**:
  * **Ahead** (Green): Logged pace exceeds required daily target.
  * **On Track** (Orange): Logged pace meets target schedule.
  * **Behind** (Red): Logged pace is behind target schedule.

---

## 6. Prakaran Folders Flow

Located in `lib/features/prakaran/`:

### **6.1 Purpose & Use Case**
Allows users to create custom folders (e.g., *"Anand Karaj"*, *"Gurpurab Keertan"*, *"Morning Routine"*) and save Shabads or specific highlighted lines into them.

### **6.2 Deep-Link Highlighting**
When saving a Tukk to a Prakaran folder, the repository stores both `shabad_id` and `verse_id`. Tapping that saved entry inside the folder opens `ShabadScreen`, automatically scrolls to that verse, and highlights it!

### **6.3 Folder Operations**
* **Create**: Enter folder name in dialog.
* **Edit / Rename**: Tap pencil icon ✏️ on any folder row $\rightarrow$ opens rename dialog $\rightarrow$ calls `PrakaranRepository.renamePrakaran(id, newName)`.
* **Delete**: Tap trash icon 🗑️ on folder row $\rightarrow$ confirms and deletes folder and its references.

---

## 7. About and Settings Flow

Located in `lib/features/about/presentation/about_page.dart`:

### **7.1 Global Controls**
* **A-Z Bold Text Mode Switch**: `boldTextSettingsProvider` toggles `isBold` globally. Sets `FontWeight.w900` / `FontWeight.bold` across all app screens.
* **Day / Night Mode Switch**: `themeModeSettingsProvider` toggles `ThemeMode.light` and `ThemeMode.dark` instantly.
* **Bundled Gurmukhi Font**: Registered in `pubspec.yaml` (`assets/fonts/MuktaGurmukhi-Regular.ttf` & `MuktaGurmukhi-Bold.ttf`) and configured in `AppTheme`.

---

### **7.2 Interactive Bilingual Feature Walkthrough**
* **Language Toggle Chip**: Switch between **EN** and **ਪੰਜਾਬੀ**.
* **Accordion State**: Starts with all feature walkthrough items closed (`_expandedIndex = -1`) by default.
* **Content**: Complete guides for Search, Reading, Prakaran, Nitnem, SGGS 1430 Angs, and Tracker.

---

### **7.3 Web App & Apple iPhone (iOS) PWA Guide**
* Direct link to `https://gurbani-voice-searcher.web.app`.
* Step-by-step Safari "Add to Home Screen" instructions for iPhone users.

---

### **7.4 Feedback & Credits**
* **Feedback Email Button**: Launches `mailto:hempreetsingh001@gmail.com` with copy-to-clipboard fallback.
* **Credits**: Attributes Gurbani dataset directly to **The BaniDB Team & Khalis Foundation**.

---

## 8. Gesture System

### **8.1 `PinchToZoomWrapper`**
Located in `lib/features/search/shared/presentation/widgets/pinch_to_zoom_wrapper.dart`:
* Wrapped around `ShabadScreen`, `BaniScreen`, and `SggsAngScreen`.
* Listens to 2-finger scale gestures (`ScaleUpdateDetails`).
* Dynamically scales `fontSizeGurmukhi` in `DisplaySettingsNotifier` smoothly without overflowing text containers.

---

### **8.2 `VishramService` Color Scheme**
Located in `lib/features/search/domain/services/vishram_service.dart`:
* **Main / Long Pauses** (`type == 'v'`): Highlighted in **Orange** (`Colors.deepOrange.shade800`).
* **Short / Secondary Pauses** (`type == 'y'`): Highlighted in **Green** (`Colors.green.shade800`).

---

## 9. Release Scripts

Located in root directory: `menu.sh` (Linux/macOS) and `menu.ps1` (Windows).

### **Interactive Menu Options**:
1. **Clean & Fetch Dependencies**: Runs `flutter clean` & `flutter pub get`.
2. **Build Shareable Android Release APK**: Generates `build/app/outputs/flutter-apk/app-release.apk`.
3. **Build Web & Deploy to Firebase Hosting**: Runs `flutter build web` & `firebase deploy --only hosting`.
4. **Build Play Store App Bundle**: Generates `build/app/outputs/bundle/release/app-release.aab`.

### **Auto-Increment Confirmation**:
Prompts `Increment version code? [y/N]` before modifying `pubspec.yaml`, preventing accidental double version jumps when building both APK and App Bundle for the same release cycle.

---

## 10. Developer Checklist

If you are a new developer or AI agent starting work on Gurbani Sagar:

1. **Running Analysis**:
   Always run `flutter analyze` before committing code to ensure **0 errors and 0 warnings**.
   ```bash
   flutter analyze
   ```

2. **Testing Database Changes**:
   If modifying database tables or schemas:
   * Update schema definitions in `lib/core/database/schema/`.
   * Test with both `shabads_offline.sqlite` and `nitnem_offline.sqlite`.

3. **Updating Settings**:
   Add new keys to `SettingsDataSource` (`lib/features/settings/data/sources/settings_data_source.dart`) and use Riverpod notifiers for UI bindings.

4. **Maintaining UI Consistency**:
   * Use theme colours (`Theme.of(context).colorScheme`), never hard-coded colours, so day/night mode works. Palette "Surmai & Basanti" lives in `lib/app/theme/app_theme.dart` (`primary` = surmai navy, `secondary` = basanti accent). Vishraam orange/green and tracker status colours are intentional exceptions.
   * Wrap reading screens in `PinchToZoomWrapper` and enable `WakelockPlus`.

**Waheguru Ji Ka Khalsa, Waheguru Ji Ki Fateh Ji!**
