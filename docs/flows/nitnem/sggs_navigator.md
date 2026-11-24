# Detailed Flow: Sri Guru Granth Sahib Ji 1430 Ang Reader

This document details the architecture, data fetching, and navigation controls for reading the complete Sri Guru Granth Sahib Ji (Ang 1 to 1430).

---

## 1. Entry Point & Integration
* **Location in App**: Injected into the Nitnem tab as a primary scripture item (immediately following Aasa Ki Var).
* **Screen**: `SggsAngScreen` (`lib/features/search/shabad/presentation/sggs_ang_screen.dart`).

---

## 2. High-Speed Local Ang Data Fetching
* **Database Query**: Queries `shabads_offline.sqlite` via `getVersesForAng(int ang, String sourceId)`.
* **SQL Condition**: `SELECT * FROM verses WHERE source_id = 'G' AND ang = ? ORDER BY verse_order ASC`.
* **Execution Time**: Indexed lookup on `idx_verses_ang` executes in **< 5 milliseconds**.

---

## 3. Navigation Controls & Direct Page Jump

### **3.1 Bottom Navigation Pill Bar**
`[ Floating Arrow Prev (<) ]   [ Center Pill: Ang X / 1430 ]   [ Floating Arrow Next (>) ]`
* **Previous Ang Button**: Decrements `ang` (`ang - 1`), disabled on Ang 1.
* **Next Ang Button**: Increments `ang` (`ang + 1`), disabled on Ang 1430.

### **3.2 Direct "Go to Ang" Numeric Jump Dialog**
* Tapping the center `Ang X / 1430` button opens an `AlertDialog` with a numeric keypad (`keyboardType: TextInputType.number`).
* Enter any page number `1` to `1430` $\rightarrow$ tap **Go** $\rightarrow$ instantly fetches and renders that Ang's verses.

---

## 4. Display Controls & Device Integration
* **Pinch-To-Zoom**: Wrapped in `PinchToZoomWrapper` for 2-finger scale gesture font scaling.
* **Display Settings**: Fully supports Vishrams (Orange/Green colored pauses), Larivaar continuous script, translations, and A-Z bold text formatting.
* **Wakelock**: `WakelockPlus.enable()` keeps the screen active throughout reading sessions.
