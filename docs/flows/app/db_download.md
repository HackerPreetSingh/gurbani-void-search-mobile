# Gurbani database download (Shabads + Nitnem)

Files: `lib/core/database/database_download_notifier.dart` (attempts, pause, resume),
`lib/core/network/file_downloader.dart` (one file, mirrors, partial file, checks),
`lib/core/database/local_database.dart` (`openOrRemoveIfDamaged`), `lib/core/di/core_providers.dart`
(`databaseStatusProvider`). UI: download card in `foundation_page.dart` and About.

## Rules
- Each file is downloaded to `<name>.part` and only swapped in after its **size and SHA-256** from
  `db_version.json` match. Without that list (offline, blocked) the attempt fails and is tried again:
  an unchecked file (e.g. a network's login page) is never saved as the database.
- A broken connection keeps the `.part` file; the next try continues there (HTTP Range). Only a wrong
  size/checksum deletes it. A `.part` that is already complete is only checked.
- 3 attempts in the foreground (3 s, 6 s apart), then "No internet connection" / "Download failed".
- **App in the background** (fix 2026-12-29): Android 16 cuts the app's network at once ("Connection
  closed while receiving data", then "Failed host lookup"). A failure while in the background does not
  use up the attempts: the download pauses (`DownloadState.paused`, text "Paused at x%: continues when
  you return to the app") and continues where it stopped when the app is open again.
- On start, a downloaded database that is not an SQLite file, or that SQLite calls "not a database" /
  "malformed", is deleted and the download card is shown again (before: the app stayed stuck until
  a reinstall).

## Gzip download removed (2026-12-30, `revert/fast-download`)
Version 1.0.1+16 downloaded gzip copies (`<name>.gz`, 80 MB, both files at once, unpacked on the phone).
At the user's wish this was removed again (revert of the `feature/fast-download` merge `ff52749`): the app
downloads the plain files one after the other, as above. The download code is the same as in `9c13a50`.
The `.gz` files and their `gz` entries in `db_version.json` stay online, because 1.0.1+16 phones use them;
the upload tool no longer makes `.gz` files. Safe for later uploads: the tool writes each database entry
in `db_version.json` fresh (no `gz`), and +16 then downloads the plain file (checked in its code). The old
`.gz` files can be deleted online after such an upload.

## Tested 2026-12-29
Phone SM-S711B (Android 16, release build with `--dart-define=RELEASE_LOGS=true`): home screen during the
download (paused at 75 MB, continued from 29 %, finished); offline tap then online after 2 s (manifest
failed twice, then downloaded with checks). Emulator: web page saved as both databases -> removed,
download card shown. Unit tests: `test/core/file_downloader_test.dart`.
