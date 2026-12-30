# Backup & Restore of the user's own data (2026-12-30, `feature/backup-restore`)

All user data lives in **one file, `user_tracker.sqlite`** (app documents folder; on the web in the
browser's storage): settings (`app_metadata`: tab order, Bani order, display settings, reminders…),
`search_history`, `trackers` + `tracker_logs`, `prakarans` + `prakaran_items` (own folders, saved Tukks,
the Collections with the user's changes). The Gurbani databases and the offline voice are not user data
(downloaded again), so they are never in a backup.

## 1. Android's own backup (automatic, Google Drive)
- `android/app/src/main/AndroidManifest.xml`: `allowBackup`, `fullBackupContent="@xml/backup_rules"`
  (Android 6-11), `dataExtractionRules="@xml/data_extraction_rules"` (Android 12+, cloud backup and
  phone-to-phone transfer). Both rules include **only** `app_flutter/user_tracker.sqlite` (+ `-wal`, not
  used today: drift writes no WAL file).
- Before: no rules, so Android tried to back up everything (~600 MB with the databases and the voice), far
  over its 25 MB limit: the app was most likely never backed up.
- Android backs up about once a day (Wi-Fi, charging, idle) if Google backup is on, and restores **when the
  app is installed** (again, or on a new phone), before the first start.
- **New install after a restore** (`NewInstallCheck` in `lib/core/database/user_data_migration.dart`): a
  marker file `app_flutter/.install_marker` (not backed up). Missing = new install: the reminders' "scheduled
  on" stamps are removed, so the reminders are scheduled again on this phone.
- **Reminders on, notifications not allowed** (e.g. restored on a new phone): when the reminders are due to
  be scheduled again, the app asks for notification permission once (no window if already allowed); refused
  = reminders off, so About shows the truth (`startDailyReminders`). Calendar reminders are scheduled from
  the restored choice without asking (they need the same permission).

## 2. Export / Import file (About → ⚙ Settings → Backup & Restore, all platforms)
- Logic: `lib/features/backup/data/user_backup.dart` (`UserBackup.export / parse / import`). File:
  `GurbaniSagar-backup-YYYY-MM-DD.json`: `{format: "gurbani_sagar_backup", version: 1, created_at, summary,
  tables: {app_metadata, search_history, trackers, tracker_logs, prakarans, prakaran_items}}`, about 2 KB to
  1-2 MB (Collections items included).
- Not exported (this device's): calendar cache and the two reminder "scheduled on" stamps.
- Saving: `lib/features/backup/data/backup_file*.dart`: Android / iPhone share menu (Drive, WhatsApp,
  Gmail, Quick Share…), macOS Save dialog (entitlement `files.user-selected.read-write`), web download.
- Import: system file picker (`file_selector`, any file; the content is checked). Wrong file: "This file
  is not a Gurbani Sagar backup." Newer backup format: "update the app first". Confirm dialog shows the
  date and what is in it. **Replaces** the user data in one transaction (a failing row = nothing changed);
  unknown columns skipped, tables missing in the backup left as they are; the calendar cache is kept.
  Then this device's reminders are cancelled and the app **reloads** (`lib/app/app_restart.dart`: fresh
  ProviderScope), so every screen reads the restored data and reminders are scheduled from it.

## Tested 2026-12-30
- Unit tests `test/features/backup/user_backup_test.dart` (round trip, device keys, bad / newer / damaged
  files with rollback, unknown columns).
- Emulator (debug, Android 16): `bmgr` local transport: backup had only `user_tracker.sqlite` (70 KB) while
  two 40 MB dummy files were in `app_flutter/`; uninstall + install restored it (tab order, Tracker,
  Prakaran), marker written on start. Export: share menu with the file; clear data + import from
  Downloads restored everything and reloaded; wrong file message; font scale 2.0 (card, dialogs).
- Web (debug, headless Chrome, narrow + wide): import of the emulator's file, reload; export downloaded the
  same data.
- Not tried: iPhone / macOS (no device here), real Google Drive backup (needs a Google account on the phone).
