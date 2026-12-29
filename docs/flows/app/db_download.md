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

## Faster download: gzip copies (2026-12-29, `feature/fast-download`)
- `tool/upload_db` (menu 3 "Both databases") also publishes `<name>.gz` (level 9, checked to unpack to
  exactly the same SHA-256) on GitHub Releases and Vercel, and lists it in `db_version.json` as
  `gz: {sha256, size}`. The plain files stay online (older app versions; fallback).
  Sizes: Shabads 268 MB -> 66 MB, Nitnem 60 MB -> 14 MB (328 -> 80 MB).
- The app downloads the `.gz` (same resume / pause / checks), unpacks it with the phone's built-in zlib
  (`lib/core/network/gzip_unpacker.dart`, off the UI thread) to `<name>.unpack`, checks the result against
  the plain file's size + SHA-256, then swaps it in. The database on the phone is byte-for-byte the same.
- **Fallback:** a `.gz` that is missing (HTTP error, e.g. 404) or fails its check switches that file to the
  plain download at once (`_switchToPlain`); network problems just retry / pause as before.
  Once gz has been stable for a while, the fallback and the plain files on the hosts could be removed
  (but older app versions still download the plain files: keep them while those are in use).
- Both databases download at the same time (one connection each), one combined progress bar.
- Testing without uploading: `--dart-define=DB_TEST_BASE=http://127.0.0.1:8088` makes the databases and
  `db_version.json` come from one local server (`adb reverse tcp:8088 tcp:8088`).
- Measured on the phone (local server over USB): Nitnem unpack 1.5 s, Shabads unpack 7.6 s (incl. SHA-256).
  Fallback tested with a missing and with a cut-off `.gz`.

## Tested 2026-12-29
Phone SM-S711B (Android 16, release build with `--dart-define=RELEASE_LOGS=true`): home screen during the
download (paused at 75 MB, continued from 29 %, finished); offline tap then online after 2 s (manifest
failed twice, then downloaded with checks). Emulator: web page saved as both databases -> removed,
download card shown. Unit tests: `test/core/file_downloader_test.dart`.
