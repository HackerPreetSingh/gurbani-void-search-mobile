# Settings screen (2026-12-30, `feature/settings-screen`)

User's wish: the About page had many settings; they now live on their own screen. About keeps the guide,
web/iPhone access, feedback, credits and version.

- **Open:** About → the "Settings" card at the top of the page (icon, name, what is inside, arrow;
  added 2026-12-31 because the gear alone was easy to miss), or the gear icon (⚙, top right). Route `/about/settings` (`AppRoute.settings`), inside the tab
  shell; like Tracker details, the tab bar / side rail is hidden there and the back arrow returns to About.
- **File:** `lib/features/settings/presentation/settings_page.dart` (`SettingsPage`). The rows, cards, dialogs
  and their code were **moved unchanged** from `about_page.dart` (same look), only grouped under small titles:
  1. **Appearance:** Text Weight (app text), Night Mode.
  2. **Reminders** (phones): Daily Path Reminders, "Allow exact time".
  3. **Voice Search** (where offline voice works): Offline Voice Search (download, Beta note, delete).
  4. **Offline Data** (phones, not the web): Gurbani Databases "Download again", Remove Offline Data.
  5. **Your Data:** Backup & Restore (Export / Import, see `backup_restore.md`).
  The web shows only Appearance and Your Data.
- **Texts that point here** say "About → Settings": reminders question and its note, voice search
  messages, the offline-voice download snackbar, the About guide (EN + PA: sections 1, 7, 10, 11; section
  11 is now "Tabs & Settings" and starts with where the gear is).

- **Voice Search on iOS / macOS 26+:** when Offline Voice Search is off the text says Apple's Punjabi
  recognition is used on the device (see `docs/flows/shabad/voice_search_apple.md`).

## Tested 2026-12-31 (Settings card)
Mac app (debug), emulator (debug, font scale 1.0 and 2.0: the card text wraps, no overflow, tapping opens
Settings), web release (400 px and 1280 px). Analyze: no issues.

## Tested 2026-12-30
Emulator (debug, Android 16): gear, all five sections, Night Mode on/off, Download dialog, back arrow,
font scale 2.0 (switch rows put the switch below the text). Web (debug, narrow + wide): Appearance + Your
Data, back to About. No errors in the logs. Analyze: no issues; 104 tests.
