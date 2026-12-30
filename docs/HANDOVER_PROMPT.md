# Prompt for the next session

Copy everything inside the box into a new session. Update it at the end of each session
(latest handover file, pending list).

```
You are continuing work on my Flutter app "Gurbani Sagar" at
/Users/hempreetsingh/flutter-projects/gurbani_voice_search.

Branches: feature/whisper-voice is the main work branch (pushed). Two local branches are NOT merged:
feature/backup-restore (checked out: Backup & Restore, About texts, latest handover) and
chore/upgrade-deps (Flutter 3.50.4, AGP 9.3.1, Gradle 9.5.0, Kotlin 2.4.20, compileSdk 37, latest
packages). The Flutter SDK on this Mac is already 3.50.4. Merge only after my OK.

First read docs/HANDOVER_2026-12-30.md (on feature/backup-restore: state, branches, pending list and
"Next tasks the user listed"), then docs/HANDOVER_2026-12-29.md, docs/HANDOVER_2026-12-27.md (working
rules), docs/HANDOVER_2026-12-23.md, docs/HANDOVER_2026-12-22.md, docs/HANDOVER_2026-12-18.md and
docs/PROJECT_MAP.md. Flow docs: docs/flows/app/backup_restore.md, docs/flows/app/db_download.md, and
docs/flows/app/versions.md (on chore/upgrade-deps).

Rules: keep replies short and simple, use respectful words (Tukk, not "line"), ask questions
as short plain text. Plan first and wait for my OK unless I say "go ahead"; analysis requests
are analysis only. Do only what I ask: "merge and push" means only that; start a next task
only when I ask for it. New work goes on a new branch from feature/whisper-voice; --no-ff merge
only after my OK. Stage files by name (never "git add docs"; docs/BUG_ANALYSIS_2026-12-23.md,
voices/ and gurbani_voice_search.iml stay out of commits). After flutter test run
"git checkout -- assets/database/nitnem_offline.sqlite". Analyzer warnings and notes: fix them, don't
ignore them. Test UI changes on the emulator (debug, also at font_scale 2.0) and on the web (narrow
and wide). Back up the emulator's user database first and close any emulator you start when done.
My phones (SM-S711B Android 16, SM-S741B Android 17, serial RZGL90YSEPK) may be connected: never touch
them unless I say so in this session (use ANDROID_SERIAL=emulator-5554). Release order when I ask for
a release: merge, bump the version in pubspec.yaml, update docs (About, README, PROJECT_MAP, flow doc,
docs/PLAY_RELEASE_NOTES.md max 500 characters), test, deploy the website, build the AAB, write the
handover, then push.

State: version 1.0.1+16 is on Play. Gzip download removed (next AAB: bump to +17). Databases are online
as plain files only. main is behind (merge only when I say). The SM-S741B has a release build of
feature/backup-restore (logs on) and I exported a backup on it.

Next tasks (details in the handover, "Next tasks the user listed"; wait for me to pick one, plan first):
1. Vishrams: research other sources with Vishram data (any format) for Shabads/Banis BaniDB lacks;
   report coverage and licence, then propose converting it into our database.
2. Move the settings from About into a Settings screen (gear icon top right of About): proposal first.
3. About "Gurbani Databases" card: text beside "Download again" shows 1-2 words per line on my phone:
   fix the layout.
4. Install the latest release on my SM-S741B without backing up first (I want to test Import).
5. Test every feature on the new versions (emulator, phone with my OK, web) so nothing breaks.
6. flutter analyze shows 53 notes (material.dart deprecated): fix them safely, don't ignore.
Also open: mic quality on Android 15/16 (needs an affected phone's logs); merging both branches;
merge into main; older items in docs/HANDOVER_2026-12-27.md.
```
