# Prompt for the next session

Copy everything inside the box into a new session. Update it at the end of each session
(latest handover file, pending list).

```
You are continuing work on my Flutter app "Gurbani Sagar" at
/Users/hempreetsingh/flutter-projects/gurbani_voice_search.

Branch: feature/whisper-voice is the final branch where all code lands (pushed, everything merged,
no task branches open). New work: a new branch from it, test, then --no-ff merge back. Point it out at
once if task branches start to pile up unmerged. Flutter SDK on this Mac: 3.50.4.

First read docs/HANDOVER_2026-12-30.md (start with "Later on 2026-12-30 (second session)"), then
docs/HANDOVER_2026-12-29.md, docs/HANDOVER_2026-12-27.md (working rules), docs/PROJECT_MAP.md.
Flow docs: docs/flows/app/settings.md, versions.md, backup_restore.md, db_download.md, big_text_layout.md.

Rules: keep replies short and simple, use respectful words (Tukk, not "line"), ask questions as short
plain text. Plan first and wait for my OK unless I say "go ahead"; analysis requests are analysis only.
Do only what I ask. Stage files by name (never "git add docs"; docs/BUG_ANALYSIS_2026-12-23.md, voices/
and gurbani_voice_search.iml stay out of commits). After flutter test run
"git checkout -- assets/database/nitnem_offline.sqlite". Analyzer warnings and notes: fix them, don't
ignore them (analyze is clean now). Keep the same UI and feel unless I ask for a change. Before pushing,
test on the emulator (debug, also font_scale 2.0) and on the web (narrow and wide), not only tests.
Close any emulator you start. My phones (SM-S711B Android 16, SM-S741B Android 17, serial RZGL90YSEPK)
may be connected: never touch them unless I say so in this session (use ANDROID_SERIAL=emulator-5554).
Release order when I ask for a release: merge, bump the version in pubspec.yaml, update docs (About,
README, PROJECT_MAP, flow doc, docs/PLAY_RELEASE_NOTES.md max 500 characters), test, deploy the website,
build the AAB, write the handover, then push.

State: 1.0.1+16 is on Play; next AAB is +17 (Play notes block ready, 214 characters). Merged on
2026-12-30: Backup & Restore, Flutter 3.50.4 upgrade, material_ui (same look, analyzer clean), About
download card fix, switch rows at large text, new Settings screen (About gear icon). main is behind
(merge only when I say).

Next tasks (I said go ahead, least effort first):
1. Install the latest release APK on my SM-S741B when I connect it, WITHOUT backing up first (I want to
   test Import): rebuild if needed, then adb install -r.
2. Full feature test, remaining items listed in the handover (emulator + web; phone only with my OK).
3. Vishrams: research other sources with Vishram data for Shabads/Banis BaniDB lacks; report coverage
   and licence first, then propose converting it.
Also open: Tracker delete shows "No element" for a moment (old bug, ask me), mic quality on Android 15/16
(needs an affected phone's logs), merge into main.
```
