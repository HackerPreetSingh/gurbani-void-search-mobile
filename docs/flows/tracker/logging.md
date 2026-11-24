# Detailed Flow: Nitnem Tracker Progress Logging

This document describes how spiritual progress entries are logged, edited, and stored in `user_tracker.sqlite`.

---

## 1. Entry Point & Modal Activation
* **Trigger**: Tapping the **"Log Progress"** button on a goal card in `TrackerListScreen` or `TrackerDetailsPage`.
* **Widget**: `ProgressUpdateModal` (`lib/features/tracker/presentation/progress_update_modal.dart`).

---

## 2. Flexible Tracking Units & Inputs
* **Raw Units Mode**: Direct numerical input (e.g. `500` counts, `10` Banis, or `25` Angs).
* **Mixed / Maala Mode** (Simran & Mool Mantar goals):
  * **Maala Field**: Number of completed Maalas (1 Maala = 108 units).
  * **Raw Units Field**: Additional remaining units.
  * **Total Calculation**: $\text{Total} = (\text{Maala} \times 108) + \text{Raw}$.

---

## 3. Date Selection & Back-Logging
* **Default**: Logged for current date (`DateTime.now()`).
* **Back-Logging**: Tapping the calendar tile opens a `showDatePicker` dialog allowing users to record missed progress for past dates.

---

## 4. SQLite Persistence & Editing
* **Database**: Inserted into `tracker_logs` table in `user_tracker.sqlite`.
* **Editing Existing Entries**: Pass `editLog` parameter to `ProgressUpdateModal` $\rightarrow$ updates existing `tracker_logs` record by `id`.
* **Multiple Intraday Entries**: Users can log multiple chunks on the same day (e.g., 2 Maalas morning + 2 Maalas evening). `TrackerViewModel` sums intraday logs automatically.
