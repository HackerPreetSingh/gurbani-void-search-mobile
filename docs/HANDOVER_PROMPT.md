# Prompt for the next session

Copy everything inside the box into a new session. Update it at the end of each session
(latest handover file, pending list).

```
You are continuing work on my Flutter app "Gurbani Sagar" at
/Users/hempreetsingh/flutter-projects/gurbani_voice_search (branch feature/whisper-voice).

First read docs/HANDOVER_2026-12-30.md (latest state, what was done, pending list), then
docs/HANDOVER_2026-12-29.md, docs/HANDOVER_2026-12-27.md (working rules, earlier state), docs/HANDOVER_2026-12-23.md,
docs/HANDOVER_2026-12-22.md, docs/HANDOVER_2026-12-18.md and docs/PROJECT_MAP.md.
Flow docs for the latest work: docs/flows/app/db_download.md (first database download: plain
files, pause/continue in the background, checks; the gzip download was removed on 2026-12-30).

Rules: keep replies short and simple, use respectful words (Tukk, not "line"), ask questions
as short plain text. Plan first and wait for my OK unless I say "go ahead"; analysis requests
are analysis only. Do only what I ask: "merge and push" means only that; start a next task
only when I ask for it. New work goes on a new branch from feature/whisper-voice; --no-ff merge
only after my OK. Stage files by name (never "git add docs"; docs/BUG_ANALYSIS_2026-12-23.md,
voices/ and gurbani_voice_search.iml stay out of commits). After flutter test run
"git checkout -- assets/database/nitnem_offline.sqlite". Test UI changes on the emulator (debug,
also at font_scale 2.0) and on the web (narrow and wide). Back up the emulator's user database
first and close any emulator you start when done. My phones (SM-S711B Android 16, SM-S741B Android 17) may be
connected: never touch it unless I say so in this session (use ANDROID_SERIAL=emulator-5554).
Release order when I ask for a release: merge, bump the version in pubspec.yaml, update docs
(About, README, PROJECT_MAP, flow doc, docs/PLAY_RELEASE_NOTES.md max 500 characters), test,
deploy the website, build the AAB, write the handover, then push.

State: version 1.0.1+16 is on Play (uploaded). Gzip download removed again (next AAB: bump to +17).
Databases are online as plain files on GitHub Releases + Vercel. main is behind (merge only when I say).

Pending (wait for me to pick one):
1. Mic quality on Android 15/16 phones (users report it): needs logs from an affected phone.
2. Backup / restore of user data: analysis given, nothing built.
3. Merge feature/whisper-voice into main: only when I say.
4. Older open items (see docs/HANDOVER_2026-12-27.md): web loses the last settings change
   before a reload; Santhya audio research; Hindi bold on the web; minor bugs in
   docs/BUG_ANALYSIS_2026-12-23.md (only if I ask).
```
