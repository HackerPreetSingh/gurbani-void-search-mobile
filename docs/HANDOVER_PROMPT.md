# Prompt for the next session

Copy everything inside the box into a new session. Update it at the end of each session
(latest handover file, pending list).

```
You are continuing work on my Flutter app "Gurbani Sagar" at
/Users/hempreetsingh/flutter-projects/gurbani_voice_search.

Branch: feature/whisper-voice is the final branch where all code lands (pushed, everything merged,
no task branches open). New work: a new branch from it, test, then --no-ff merge back. Point it out at
once if task branches start to pile up unmerged. Flutter SDK on this Mac: 3.50.4.

First read docs/HANDOVER_2026-12-30.md (start with "Release 1.0.1+18"), then
docs/HANDOVER_2026-12-29.md, docs/HANDOVER_2026-12-27.md (working rules), docs/PROJECT_MAP.md.
Flow docs: docs/flows/nitnem/reading.md (3.1 Vishrams), docs/flows/app/db_download.md (backups),
settings.md, versions.md, backup_restore.md, big_text_layout.md, seo_pages.md (website pages, Search
Console), docs/flows/shabad/voice_search_web.md (website voice search).

IMPORTANT, every session: Google Search Console lets me "Request indexing" for only ONE address per day
(in total, all my sites). My general list is ~/SEARCH_CONSOLE_TODO.md (not in this repo). At the start of
each session (and when we finish), remind me of the next open address there, ask whether I did the last
one, and write the date in its "Done" column when I say it is done.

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

State: AAB 1.0.1+18 is built (I upload it to Play); website is on +18 with website voice search
(app's matcher), SEO Bani pages (/banis/, sitemap) and the Google Search Console tag. New databases with Vishrams
for Sri Dasam Granth and Bhai Gurdas Ji's Vaaran (from Shabad OS, only where BaniDB had none) are online;
the old databases are backed up locally, on GitHub (release offline-data-backup-2026-12-30) and on Vercel
(backup/...). main is behind (merge only when I say).

Next tasks:
0. Website: I try voice search in Safari. Search Console: verified with the tag in web/index.html
   (keep it); sitemap.xml submitted by me; Request indexing ONE address per day from ~/SEARCH_CONSOLE_TODO.md
   (remind me, see IMPORTANT above; no Gurbani Sagar page done yet). Bing: import from Google.
   I upload AAB 1.0.1+18 to Play (notes block in docs/PLAY_RELEASE_NOTES.md).
1. Install build/app/outputs/flutter-apk/app-release.apk (1.0.1+18) on my SM-S741B when I connect it,
   WITHOUT backing up first (I want to test Import): adb install -r.
2. I am testing the new Vishrams with some users; I will tell you if they need changes.
Also open: mic quality on Android 15/16 (needs an affected phone's logs), merge into main.
```
