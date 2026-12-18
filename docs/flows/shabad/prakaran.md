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
- Contents (version 5): Prakash Purab (10 Gurus + Guru Granth Sahib Ji), Gurta Gaddi,
  Joti Jot, Shaheedi Purab, Festivals, Bhagto Ke Dihaare (not "Jayanti"), Life Events,
  Sangrand (Barah Maha,
  12 months), Themes (19). Every `verse_id` was checked against `shabads_offline.sqlite`.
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
1. Open the Mac app from Finder, edit the **Collections** tab (add/rename/delete folders and
   Shabads like a normal user), then quit the app.
2. `./tool/upload_db.sh` → **8 Publish Predefined Prakarans**:
   `bin/export_prakarans.dart` reads the Mac app's `user_tracker.sqlite`
   (`~/Library/Containers/com.example.gurbaniVoiceSearch/Data/Documents/`), checks every
   Shabad exists in `assets/database/shabads_offline.sqlite`, shows what changed, asks, writes
   the JSON with the next version, then uploads it to both hosts and verifies them.
3. Phones get it the next time Prakarans is opened. Commit `assets/prakarans/` so new
   installs start with it.
   Note: if the JSON was edited by hand (as for versions 4 and 5), open the Mac app once first so it
   applies the new version; then the export starts from it.
