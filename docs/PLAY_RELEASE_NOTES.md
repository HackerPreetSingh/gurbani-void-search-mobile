# Play Store release notes ("What's new")

Paste the block between the tags into Play Console → Release → "Release notes".
Rules: at most **500 characters** per language (tags not counted). The tag must match
a language of the store listing (`<en-US>` here; use `<en-GB>`/`<en-IN>` if that is the
listing's language). More languages can be added as more blocks, e.g. `<pa>` … `</pa>`.

When a feature is merged, add a short line under **Next release**. When a release goes out,
move the block under **Released** with its version and date.

## Next release

(nothing yet)

## Released

**1.0.1+19** (2026-12-31, AAB built for the user; upload by the user): from `feature/whisper-voice` with
`feature/apple-voice` (About: Settings card at the top; guide EN + PA). Not for Play: Apple's on-device
Punjabi voice search in the iPhone / Mac app (iOS / macOS 26+). Android voice search unchanged (checked).
Website deployed the same day (Settings card). 80 characters.

```
<en-US>
• About: a clear Settings card at the top, easy to find
• Fixes and improvements
</en-US>
```

**1.0.1+18** (2026-12-30, AAB built for the user; upload by the user): from `feature/whisper-voice` with
`fix/web-voice-search` (About → Search: one sentence, EN + PA, on website voice search),
`fix/about-link-overflow` (About web link wraps at large text sizes) and `fix/about-web-card` (About web
link shows the real address `gurbani-voice-searcher.web.app`, was `gurbani-sagar.web.app`; the iPhone
Home Screen note no longer says it works offline). Website deployed the same day with the website-only
work: `fix/web-voice-search` (voice search with the app's matcher) and `feature/seo-web` (Bani pages for
search engines, `robots.txt`, `sitemap.xml`, Search Console tag). 109 characters.

```
<en-US>
• Website voice search now finds the right Tukk in Chrome and Safari (link in About)
• Fixes and improvements
</en-US>
```

**1.0.1+17** (2026-12-30, AAB built for the user; upload by the user): from `feature/whisper-voice` with
`feature/backup-restore`, `chore/upgrade-deps` (Flutter 3.50.4), `fix/download-card-layout`,
`chore/material-ui`, `feature/settings-screen`, `fix/bani-order-drag`, `fix/tracker-delete-flash`,
`feature/shabados-vishrams`, `fix/vishram-comma-main`. New databases (Shabad OS Vishrams) online since
2026-12-30. Website deployed the same day. 310 characters.

```
<en-US>
• Backup & Restore: save your Trackers, Prakarans, history and settings in one file, and bring them back after a reinstall or on a new phone
• New Settings screen: tap the gear (⚙) in About
• Vishrams for Sri Dasam Granth and Bhai Gurdas Ji's Vaaran (About → Settings → Download again)
• Fixes and improvements
</en-US>
```

**1.0.1+16** (2026-12-29, uploaded by the user, confirmed 2026-12-30): AAB built from `feature/whisper-voice` after merging `fix/db-download`
(pause in the background and continue, files always checked, damaged databases removed on start) and
`feature/fast-download` (gzip copies, 80 MB instead of 330 MB, both files at once). The `.gz` files are
online (GitHub + Vercel) since 2026-12-29. Website deployed the same day. 227 characters (only what is
new since +15, which the user has uploaded).

```
<en-US>
• First download of the Gurbani database about 3x faster (80 MB instead of 330 MB)
• Download pauses when you leave the app and continues where it stopped
• A broken download no longer needs a reinstall
• Fixes and improvements
</en-US>
```

**1.0.1+15** (built 2026-12-27, uploaded by the user): AAB built from `feature/whisper-voice` after merging
`feature/gurbani-visibility` (Gurmukhi switch, pinch for all texts, Vishrams in Hindi, gear names not
cut); contains everything below, incl. tab hints and big text layout. Website deployed the same day.
Block below: 498 characters (lines merged to make room for the Gurmukhi/Hindi/English and pinch lines).

Earlier note: the user built **1.0.1+14** (contains everything below, incl. the Calendar; calendar JSON is
online). If +14 is uploaded with the block below, move it under **Released**.

**1.0.1+12** was built on 2026-12-23 but does **not** contain the Hukamnama tab, tab moving, English
transliteration, SGGS continue/swipe, English Bani names and the two text weights (merged later that
day): bump the version (1.0.1+13) and build a new AAB before uploading. Not uploaded yet.
Covered by "Fixes and improvements": Offline Voice switch fix, database transactions really atomic
(also the reason the Collections took minutes), real Gurmukhi font files (the old ones were broken).
Collections v7 (Kirtan Topics, 28 topics) is also online: older app versions get it too.
Remove any line that is already in the current Play version. 495 characters.
Tabs line (2026-12-27, `feature/tab-hints`): new default order (everyone once), fade + arrows at the
edges, one-time slide hint (waits until the first-start questions / permission windows are gone).
**Not in the +14 AAB**: needs a version bump and a new build first.
Covered by "Fixes and improvements" (2026-12-27, `feature/big-text-layout`): with large system text,
buttons move below their text instead of squeezing it (About, gear dialog, Tracker, Collections).
Calendar line (2026-12-26): only true once `feature/nanakshahi-calendar` is merged and in the AAB;
upload the calendar first (`./tool/upload_db.sh 10`). Covered by "Fixes and improvements": the
bottom bar scrolls sideways when the tabs don't fit.

```
<en-US>
• New Calendar: Nanakshahi dates, Gurpurab reminders
• New Hukamnama tab: Sri Harmandir Sahib, since 2002
• Tabs: new order; hold and drag to move
• Read Gurbani in Gurmukhi, Hindi or English letters
• Vishrams in Hindi too; pinch zooms all texts
• Sri Guru Granth Sahib Ji: continue at your last Ang
• Bani names in English; text Normal or Bold
• Daily Path reminders with a Tukk of Gurbani
• Collections: Kirtan Topics; faster search
• Share as a picture; Banis in groups
• Fixes and improvements
</en-US>
```
