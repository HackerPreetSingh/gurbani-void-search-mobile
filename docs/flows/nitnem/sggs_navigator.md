# Detailed Flow: Sri Guru Granth Sahib Ji 1430 Ang Reader

This document details the architecture, data fetching, and navigation controls for reading the complete Sri Guru Granth Sahib Ji (Ang 1 to 1430).

---

## 1. Entry Point & Integration
* **Location in App**: Banis tab, group "Popular Banis" (virtual Bani id `AppConstants.sggsVirtualId`,
  added by `BanisNotifier._withSggs` on phones **and on the web**); in "My order" it follows Aasa Ki Var by default.
* **Opens at the last Ang read** (`sggsLastAngProvider` in `bani_providers.dart`, settings key `sggs_last_ang`;
  saved whenever the Ang changes, also when opened from a link). First time: Ang 1.
* **Screen**: `SggsAngScreen` (`lib/features/search/shabad/presentation/sggs_ang_screen.dart`), route `/sggs/:ang`.
  The bottom tab bar is hidden on this screen (more room to read), like on the Bani screen.
* (A big card at the top of the Banis tab was tried on 2026-12-23 and removed at the user's wish.)

---

## 2. Ang Data Fetching
* **Phones**: `shabads_offline.sqlite` via `getVersesForAng(int ang, String sourceId)`:
  `SELECT * FROM verses WHERE source_id = 'G' AND ang = ? ORDER BY id ASC` (indexed, < 5 ms).
* **Web / no offline DB**: BaniDB `GET /v2/angs/{ang}/G` (`RemoteSearchDataSource.getAng`, field `page`).

---

## 3. Navigation Controls & Direct Page Jump

### **3.1 Swipe and arrows**
* One Ang per page (`PageView`, 1430 pages, the next Ang is prepared before the swipe).
  **Swipe left = next Ang, swipe right = previous Ang**; each Ang keeps its own scroll position.
* Bottom bar: `[ < ]   [ Ang X / 1430 ]   [ > ]`. The arrows slide to the previous / next Ang;
  disabled on Ang 1 and Ang 1430.

### **3.2 "Go to Ang" dialog (`GoToAngDialog`)**
* Tap `Ang X / 1430`: numbers only (max 4 digits), Enter or **Go**.
* Only 1–1430 is accepted (`SggsAngScreen.parseAng`); otherwise the field says "Ang 1 to 1430, please".

---

## 4. Display Controls & Device Integration
* **Pinch-To-Zoom**: Wrapped in `PinchToZoomWrapper` for 2-finger scale gesture font scaling.
* **Display Settings**: the Shabad settings (meanings, English / Hindi transliteration, Vishrams, Larivaar, text weight).
* **Share**: Copy / Share as image of the Ang shown.
* **Wakelock**: `WakelockPlus.enable()` keeps the screen active throughout reading sessions.

## Tests
`test/features/search/domain/bani_names_en_test.dart` ("Go to Ang accepts only 1 to 1430").
