# Prompt for the next session

Copy everything inside the box into a new session. Update it at the end of each session
(latest handover file, pending list).

```
You are continuing work on my Flutter app "Gurbani Sagar" at
/Users/hempreetsingh/flutter-projects/gurbani_voice_search.

Branch: feature/whisper-voice is the final branch where all code lands (pushed, everything merged,
no task branches open; only main and poc/whisper besides it). New work: a new branch from it, test,
then --no-ff merge back. Point it out at once if task branches start to pile up unmerged.
Flutter SDK on this Mac: 3.50.4. This Mac runs macOS 27 with Xcode 26 (iOS 26 Simulator).

First read docs/HANDOVER_2026-12-31.md (start with "Release 1.0.1+19"), then
docs/HANDOVER_2026-12-30.md, docs/HANDOVER_2026-12-27.md (working rules), docs/PROJECT_MAP.md.
Flow docs: docs/flows/shabad/voice_search_apple.md (iPhone/Mac voice search), voice_search_web.md
(website voice search), docs/flows/app/settings.md, db_download.md, versions.md, backup_restore.md,
big_text_layout.md, seo_pages.md (website pages, Search Console), docs/flows/nitnem/reading.md (3.1 Vishrams).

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
test on the emulator (debug, also font_scale 2.0) and on the web (narrow and wide), not only tests; for
Apple work also the Mac app. Close any emulator or simulator you start. Never screenshot my whole Mac
screen (only the app's own window). My phones (SM-S711B Android 16, SM-S741B Android 17, serial
RZGL90YSEPK) may be connected: never touch them unless I say so in this session (use
ANDROID_SERIAL=emulator-5554). Release order when I ask for a release: merge, bump the version in
pubspec.yaml, update docs (About, README, PROJECT_MAP, flow doc, docs/PLAY_RELEASE_NOTES.md max 500
characters), test, deploy the website, build the AAB, write the handover, then push.

State: AAB 1.0.1+19 is built (I upload it to Play; notes block in docs/PLAY_RELEASE_NOTES.md); website
is on +19. New in +19: About has a Settings card at the top. The iPhone/Mac app now uses Apple's
on-device Punjabi voice recognition on iOS/macOS 26+ (default there); Android voice is unchanged. A
release Mac app is in build/macos/Build/Products/Release/ (for this Mac only). main is behind (merge
only when I say).

Next tasks:
0. I upload AAB 1.0.1+19 to Play. Search Console: next open address in ~/SEARCH_CONSOLE_TODO.md is #2
   (https://gurbani-voice-searcher.web.app/), one per day (remind me). Bing: import from Google.
1. Install build/app/outputs/flutter-apk/app-release.apk (1.0.1+19) on my SM-S741B when I connect it,
   WITHOUT backing up first (I want to test Import): adb install -r.
2. Safari voice search on the website is still poor (Apple has no Punjabi for websites): look at it
   later only when I ask.
3. I am testing the new Vishrams with some users; I will tell you if they need changes.
Also open: Apple voice on a real iPhone (I have none now), mic quality on Android 15/16 (needs an
affected phone's logs), merge into main.
```
