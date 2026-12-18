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

## 4. Navigation inside a Bani ("Jump to")
Every Bani is one continuous list, titled with the Bani's name. The list icon opens
"Jump to" (sections and Pauris built from the Nitnem DB): Sukhmani Sahib = 24 Ashtapadis
(Saloks in dark blue, reopens at the last one read), Asa di Vaar = Chant 1–24, Jaap Sahib =
its Chhands, Vaars = Pauris with their Saloks. Details: [bani_navigation.md](bani_navigation.md).
(The old Sukhmani page-per-Ashtapadi view with arrows was removed on 2026-12-18.)
