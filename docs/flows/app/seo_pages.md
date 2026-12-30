# Website pages for search engines (SEO)

Goal: people who search Google or Bing for "japji sahib path", "rehras sahib", "gurbani" etc. find the
website `https://gurbani-voice-searcher.web.app`. Everything is free (Firebase Hosting free plan, no own
domain).

## Why separate pages
The app is drawn on a canvas, so search engines see almost no text in it (before 2026-12-30 only the
title "Gurbani Sagar" and "Offline-first Gurbani search."). Plain HTML pages with the Gurbani text give
them something to rank.

## What is built
- `web/index.html` (the app's page): title, description, link preview tags (WhatsApp, Facebook, X),
  Google structured data (`WebApplication`, free), a viewport tag (Flutter writes the same one when it
  starts), and a short intro (icon, name, one line, links to the Nitnem Bani pages). The intro is seen
  only while the app loads; the app is drawn on top of it and the tab title goes back to "Gurbani Sagar".
  After the first frame it becomes `inert`: no Tab focus, no find in page, no screen reader (it stays
  in the page for search engines). No dark colours: the page behind the app stays white, as before.
- `bin/build_seo_pages.dart` (logic in `bin/src/seo_pages.dart`, test `test/tool/seo_pages_test.dart`)
  writes into the finished web build (`build/web`), from `assets/database/nitnem_offline.sqlite`:
  - `/banis/`: all Banis in the groups of the app's Banis tab (coloured tiles, Gurmukhi + English
    names; Sri Guru Granth Sahib Ji opens the app's Ang reader). The groups are a copy of
    `BaniGroups.all` (that file needs Flutter); a test checks both stay the same.
  - `/banis/<name>/` for each of the 104 Banis: SGPC Maryada Tukks (`exists_sgpc`), Gurmukhi with
    Vishram colours, Hindi transliteration (same colours when its words match), English
    transliteration; Hindi / English / Vishram switches (remembered in the browser); "Open in Gurbani
    Sagar" (`/#/nitnem/<id>`, opens that Bani in the app); previous / next Bani; Nitnem links;
    credits (BaniDB / Khalis Foundation, Shabad OS). No meanings (licences not checked).
  - Names: the app's English names (`BaniNamesEn`); some addresses and titles use the name people
    search for (`chaupai-sahib`, `kirtan-sohila`, `tav-prasad-savaiye`) plus "Also called" names.
  - `robots.txt` (everything allowed) and `sitemap.xml` (home, list, every Bani page).
  - Look of the app (colours from `app_theme.dart`, `gurbani_verse_view.dart`, `gurbani_header.dart`):
    ivory background, top bar with back arrow + Gurmukhi name + "Open in app", grey header band,
    centred bold Gurmukhi, Hindi in red, English in blue-grey, Saloks of Sukhmani Sahib in blue,
    floating arrows to the previous / next Bani. Day / night follow the phone's or computer's setting.
    Two colours are one shade darker than the app's (Vishram orange, blue-grey) for the contrast check.
  - About 9.6 MB in all (Sukhmani Sahib, the biggest, is ~106 KB when sent compressed).
- The app uses `#` addresses (`/#/nitnem/2`), so these folders never clash with it. Firebase serves a
  file when it exists, else the app (`firebase.json` unchanged); `/banis/japji-sahib` redirects to
  `/banis/japji-sahib/`.
- Deploy: `menu.sh` / `menu.ps1` option 3 runs `flutter build web`, then the generator, then
  `firebase deploy --only hosting`. When the Nitnem database changes, the next deploy updates the pages.

## Checked (2026-12-30, local Firebase Hosting emulator)
Lighthouse: SEO 100 on the home page, the list and Bani pages; Bani pages performance 99-100,
accessibility 100, best practices 100 (after the app-look update, 2026-12-30). Phone width (390, 360) and wide (1280), light and dark; the app still loads and works as before,
"Open in Gurbani Sagar" opens the Bani.

## After deploying (needs the owner's Google account, free)
1. Google Search Console (search.google.com/search-console): Add property → "URL prefix" →
   `https://gurbani-voice-searcher.web.app/` → verify with "HTML tag" (its `content` value goes into
   `web/index.html` as `<meta name="google-site-verification" content="…">`, then deploy).
   Done 2026-12-30: the tag is in `web/index.html` (keep it there, or Search Console loses access).
2. Sitemaps → submit `sitemap.xml` (covers all 106 pages; no daily limit). URL inspection →
   "Request indexing" for the main pages, **one per day** (see the queue below).
3. Bing Webmaster Tools: "Import from Google Search Console".
4. Links from other places help most: the Play Store listing (once public), Gurdwara websites,
   Sikh groups and forums.

## Request indexing queue: ONE address per day (IMPORTANT, remind the user)
On 2026-12-30 Search Console said "quota exceeded" after one request: this site can request indexing for
**only one address per day**. Every session: remind the user of the next address below, and tick it here
when the user says it is done. Everything else is found through the sitemap anyway (just slower).

| # | Address | Done |
|---|---------|------|
| 1 | https://gurbani-voice-searcher.web.app/ | 2026-12-30 (first request; user to confirm which one) |
| 2 | https://gurbani-voice-searcher.web.app/banis/ | |
| 3 | https://gurbani-voice-searcher.web.app/banis/japji-sahib/ | |
| 4 | https://gurbani-voice-searcher.web.app/banis/rehras-sahib/ | |
| 5 | https://gurbani-voice-searcher.web.app/banis/kirtan-sohila/ | |
| 6 | https://gurbani-voice-searcher.web.app/banis/sukhmani-sahib/ | |
| 7 | https://gurbani-voice-searcher.web.app/banis/jaap-sahib/ | |
| 8 | https://gurbani-voice-searcher.web.app/banis/chaupai-sahib/ | |
| 9 | https://gurbani-voice-searcher.web.app/banis/anand-sahib/ | |
| 10 | https://gurbani-voice-searcher.web.app/banis/tav-prasad-savaiye/ | |
| 11 | https://gurbani-voice-searcher.web.app/banis/ardas/ | |
| 12 | https://gurbani-voice-searcher.web.app/banis/asa-di-vaar/ | |
| 13 | https://gurbani-voice-searcher.web.app/banis/dukh-bhanjani-sahib/ | |
| 14 | https://gurbani-voice-searcher.web.app/banis/shabad-hazare/ | |
| 15 | https://gurbani-voice-searcher.web.app/banis/aarti/ | |
| 16 | https://gurbani-voice-searcher.web.app/banis/laavan/ | |
| 17 | https://gurbani-voice-searcher.web.app/banis/salok-mahalla-9/ | |
| 18 | https://gurbani-voice-searcher.web.app/banis/akal-ustat/ | |
| 19 | https://gurbani-voice-searcher.web.app/banis/chandi-di-vaar/ | |
| 20 | https://gurbani-voice-searcher.web.app/banis/barah-maha-majh/ | |

After these 20, stop: the other pages come through the sitemap. Check Search Console → Pages (indexed
count) and Performance (searches that bring visitors) about once a week instead.

## Cost limit
Firebase's free plan has a daily download limit (check the exact number in the Firebase console →
Hosting → Usage). A Bani page is small; the app itself is about 5-10 MB on a first visit. If the limit
is reached the site stops for the rest of that day (nothing is charged).

## Later (not built)
Pages for the 1430 Angs of Sri Guru Granth Sahib Ji (`/sggs/ang-1/` …), Hukamnama.
