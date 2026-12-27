# Flow: Daily Hukamnama tab (and moving the main tabs)

## 1. What the user sees
- Main tab **Hukamnama** (6 tabs, default order since 2026-12-27: Search, Banis, Tracker, Calendar,
  Hukamnama, About; see `docs/flows/app/tab_bar.md`).
- Today's Hukamnama of **Sri Harmandir Sahib, Sri Amritsar**: date, Ang, the Shabad(s)
  (some days 2-3 Shabads, e.g. Salok + Salok + Pauri of a Vaar).
- Previous / next day arrows; tap the date to choose any day back to 2002-01-01; "Back to today".
- Same display settings as Shabads (gear), Copy / Share, pinch-to-zoom, pull down to refresh.
- No internet: the newest saved Hukamnama with the note "No internet: showing the last saved Hukamnama."

## 2. Source (decided with the user on 2026-12-23)
- BaniDB only: `GET https://api.banidb.com/v2/hukamnamas/today` and `/v2/hukamnamas/{year}/{month}/{day}`
  (fields `date.gregorian`, `shabadIds`; 404 for days outside the archive). Sri Harmandir Sahib only.
- Researched 2026-12-23: no official structured source for other Gurdwaras. Takht Sachkhand Sri Hazur
  Sahib posts its Hukamnama as a web page only (an unofficial GitHub archive matches it to Shabad OS IDs
  by text, with a "confidence"); Patna Sahib, Bangla Sahib, Keshgarh Sahib etc.: aggregator web pages only.
  So: Sri Harmandir Sahib only for now.

## 3. Storage (user's rules: own small file, last 30 days, existing DBs only read)
- `hukamnama.json` in the app documents folder: `{"version":1,"days":{"2026-12-23":[2542], ...}}`
  (date + Shabad IDs only). Written via a temporary file + rename.
- Kept: the last 30 days up to the newest day (`HukamnamaRepository.isKept` / `prune`); older entries are
  removed from this file whenever it is written. Older days are fetched online when opened, never saved.
- Web: kept in memory only (`hukamnama_file_stub.dart`).
- The Gurbani text comes from the offline Shabads DB (`shabadDetailsProvider`, same Shabad IDs as BaniDB;
  falls back to BaniDB `/shabads/{id}` without the offline DB / on the web). No database is written.
- Online calls time out after 15 s (receive), then the saved file is used.

## 4. Code
- `lib/features/hukamnama/domain/hukamnama_entry.dart` (date + IDs, BaniDB parsing)
- `lib/features/hukamnama/data/hukamnama_repository.dart` (`latest()`, `forDay()`), `hukamnama_file*.dart`
- `lib/features/hukamnama/presentation/hukamnama_providers.dart`, `hukamnama_screen.dart`
- Route `/hukamnama` (`AppRoute.hukamnama`).

## 5. Moving the main tabs
- Press and hold a tab in the bottom bar, drag it onto another tab: it takes that place
  (`_DraggableTab` in `lib/app/shell/app_shell.dart`, `LongPressDraggable` + `DragTarget`; the tab's
  long-press tooltip is off so the hold starts the drag).
- Order saved as `tab_order` (list of paths) in the user's settings (`lib/app/shell/tab_order.dart`).
  Unknown paths are dropped; tabs added in a later update go at the end.
- Wide screens (side rail, width >= 840, e.g. the web on a computer): the rail's icon and label are
  draggable the same way (`_railTab`). Works with a finger and with a mouse (hold the button, then
  move); checked in Chrome on 2026-12-23 (rail and narrow bottom bar).
- Tab labels keep their normal size; when the 6 tabs don't fit, the bottom bar scrolls sideways with
  edge arrows and a one-time slide hint (`docs/flows/app/tab_bar.md`).
- `tab_order_version`: everyone was reset once to the new default order (2026-12-27).

## Tests
`test/features/hukamnama/hukamnama_repository_test.dart` (today saved; 30-day rule; offline from the
file; old days removed; broken file ignored) and `test/app/tab_order_test.dart`.
