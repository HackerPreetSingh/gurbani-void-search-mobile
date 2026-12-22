# Flow: Prakaran (Shabad Folders)

Folders of Shabads, kept in `user_tracker.sqlite` (`prakarans`, `prakaran_items`).
Folders can hold folders (`parent_id`) and Shabads, at any depth. Everything is editable.

## Screens
- **`PrakaranListScreen`** (folder icon, top left of Search): two tabs.
  - **Collections**: top-level folders with `preset_id` set (predefined ones, plus any
    folder made here with +).
  - **My Prakarans**: the user's own top-level folders, newest first.
  - **+** creates a folder on the open tab.
- **`PrakaranDetailsScreen`**: sub-folders first, then Shabads. Folder icon in the top bar =
  new folder inside. Rename/delete on every folder (delete removes everything inside it).
  Tapping a Shabad opens it, scrolled to the saved `verse_id`.
- **`AddToPrakaranDialog`** (Shabad screen, "Add Folder" icon): the user's folders as an
  indented tree, then a "Collections" line that starts folded (tap to open); inside it,
  folders with sub-folders fold too (arrow on the right). Or "Create New Prakaran".
- Shared folder row and dialogs: `widgets/prakaran_folder_tile.dart`.

## Predefined Prakarans (Collections)
- Data: `assets/prakarans/predefined_prakarans.json` (built into the app) and the same file
  online (GitHub Releases + Vercel, `AppConstants.prakaransDownloadUrls`). A tree of
  `{id, name, folders, shabads: [{shabad_id, verse_id, title}]}` with a `version`.
- Contents (version 6, 5997 entries): Prakash Purab (10 Gurus + Guru Granth Sahib Ji), Gurta Gaddi,
  Joti Jot, Shaheedi Purab, Festivals, Bhagto Ke Dihaare (not "Jayanti"), Life Events,
  Sangrand (Barah Maha, 12 months), Themes (19), **Kirtan Topics (ਕੀਰਤਨ ਪ੍ਰਕਰਣ)** (203 topics,
  A-Z; see "Kirtan Topics from PDFs" below). Every `verse_id` is checked against
  `shabads_offline.sqlite` before publishing. Version 5 (262 entries) is kept in
  `backups/collections/`.
  Sync of v5 -> v6 (5997 entries): ~0.8 s on the Mac (test below).
  A Shabad may appear only once per folder (items are keyed `folderId/shabadId`).
- `prakaranPresetsReadyProvider` (once per app run, before any folder list): applies the
  built-in copy, then fetches the online copy in the background; lists refresh if it was newer.
- `PrakaranRepository.syncPresets` copies it into the user's database, only when `version`
  is newer than the last applied one (`app_metadata` key `prakaran_presets_version`):
  - new folders/Shabads are added once (`prakaran_presets_seen`), so what the user deleted
    never comes back;
  - a renamed folder takes the new name only if the user hadn't renamed it (`preset_name`);
  - a folder's parent follows the JSON (the publisher can regroup folders);
  - Shabads dropped from the JSON are removed (`preset_key`); dropped folders are removed
    only when nothing of the user's is left in them;
  - folders/Shabads already on the device that match a JSON entry are linked, not
    duplicated (the publisher's own Mac).
- Tests: `test/features/prakaran/prakaran_sync_test.dart`.

## Publishing an update (maintainer)
The JSON file is the single source of truth (version 5 published 2026-12-18, version 6
published 2026-12-22). Before a big change, keep the online copy in `backups/collections/`.
1. **Edit** `assets/prakarans/predefined_prakarans.json` (or ask the coding assistant:
   "add <Shabad> to <folder>"). A Shabad entry only needs `"verse_id"` (verses.id of the line
   to open at); `shabad_id` and `title` are filled in. Keep folder `id`s as they are (phones
   remember them); a new folder needs a new unique `id`.
2. **Publish**: `./tool/upload_db.sh 8`. `bin/check_prakarans.dart` checks every entry
   against `assets/database/shabads_offline.sqlite` (and the same Shabad only once per
   folder), compares with the copy online and sets the next `version` if anything changed;
   then it is uploaded to both hosts and verified. Nothing changed → nothing uploaded.
3. **Commit** `assets/prakarans/` so new installs start with it. Phones get the update the
   next time Prakarans is opened.

Optional: editing in the Mac app's **Collections** tab still works: quit the app, then
`./tool/upload_db.sh 9` (`bin/export_prakarans.dart` writes the JSON from the Mac app's
`user_tracker.sqlite`, then step 2 runs).

## Kirtan Topics from PDFs (2026-12-22)
The "Kirtan Topics (ਕੀਰਤਨ ਪ੍ਰਕਰਣ)" folder (203 topics, A-Z) and the extra Shabads in some Themes /
Festivals folders come from 5 Kirtan "dharna copy" PDFs (kept in `temp/`, not committed).
Rules: **Gurbani only** (Sri Guru Granth Sahib Ji + Sri Dasam Granth), only **exact** matches
(every Tukk of a quote is a complete DB Tukk of one Shabad); dharnas / poems / Bhai Gurdas Ji
etc. are never added; anything unsure goes to a review list for the maintainer.
1. `swift tool/pdf_collections/extract.swift <pdf> temp/review/<name>.txt` (text, old ASCII font)
2. `dart run bin/pdf_collections.dart temp/review/<name>.txt temp/review/<name> <run options>`
   (run options are in `tool/pdf_collections/<name>.json`, e.g. the topic pages from the PDF's
   index) → `report.md`, `review.md` (tick `[x]` to add a doubtful one), `matches.json`.
3. `dart run bin/pdf_collections_apply.dart tool/pdf_collections/<name>.json temp/review/<name>`
   (additive; same topic name from several PDFs = one folder; `merge_into` = an existing folder),
   then `dart run bin/check_prakarans.dart`.
