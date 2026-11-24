# Detailed Flow: Nitnem & Bani Reading Suite

This document describes how Nitnem Banis are loaded, reordered, filtered by Maryada version, rendered, and navigated.

---

## 1. Selection & Drag-and-Drop Reordering
* **Screen**: `NitnemScreen` (`lib/features/search/presentation/nitnem_screen.dart`).
* **Bani List Provider**: `banisListProvider` fetches the list of daily Banis from SQLite.
* **Routine Reordering**: Users can hold and drag any Bani card up or down in `ReorderableListView`. Reordering calls `banisListProvider.notifier.reorder()`, which serializes the custom order into SQLite `app_metadata` (`nitnem_banis_order`).

---

## 2. Multi-Maryada Version Filtering
* **Enum**: `BaniMaryada` (`SGPC` Default / Darbar Sahib, `Damdami Taksal`, `Budha Dal`, `Medium`).
* **Settings Selector**: `BaniSettingsDialog` provides a 1-tap Maryada dropdown.
* **Filtering Logic**: In `BaniScreen`, verses are filtered dynamically based on `existsSGPC`, `existsTaksal`, `existsBudhaDal`, `existsMedium`.

---

## 3. Special Reading Components & Modes

### **3.1 Vishram Pauses (`VishramService`)**
* **Main / Long Pauses** (`type == 'v'`): Highlighted in **Orange** (`Colors.deepOrange.shade800`).
* **Short / Secondary Pauses** (`type == 'y'`): Highlighted in **Green** (`Colors.green.shade800`).

### **3.2 Larivaar Continuous Script Mode**
* Strips spaces between Gurmukhi words (`gurmukhi.replaceAll(' ', '')`) to render traditional continuous script.

### **3.3 Jaap Sahib Paragraph View (`BaniParagraphView`)**
* Groups stanzas into pothi-style word-level paragraphs with dark mode support.

### **3.4 Pinch-to-Zoom Gesture (`PinchToZoomWrapper`)**
* 2-finger scale gesture dynamically scales `fontSizeGurmukhi` in `DisplaySettingsNotifier`.

---

## 4. Sukhmani Sahib Ashtapadi Suite (`baniId == 31`)
* **24-Ashtapadi Pagination**: `_prepareSections()` splits Sukhmani Sahib into 24 distinct Ashtapadis.
* **Salok Body Styling**: Salok body verses are styled in **Dark Blue** (`#0D47A1` in Light Mode, `Colors.lightBlueAccent` in Dark Mode).
* **Ashtapadi Position Memory**: Automatically restores and saves the last read Ashtapadi index (`0` to `23`) in SQLite `app_metadata` (`sukhmani_ashtapadi_index`).
* **Ashtapadi Jump List Modal (`_showAshtapadiJumpDialog`)**:
  * Tapping `Ashtapadi X ▾` in the AppBar or the bottom navigation button opens a 24-item `ListView.separated`.
  * Subtitle displays `Ashtapadi X : <First Line of Ashtapadi Body>` (skipping header tokens like `"ਸਲੋਕੁ ॥"`).
* **Scroll-Aware Auto-Hiding Navigation Bar**:
  * Listens to `UserScrollNotification`:
    * **Scroll DOWN**: Center `Ashtapadi X / 24` pill button smoothly fades out (`AnimatedOpacity` = `0.0`).
    * **Scroll UP**: Center button fades back in (`1.0`).
  * Previous (`<`) and Next (`>`) floating action buttons stay permanently visible.
