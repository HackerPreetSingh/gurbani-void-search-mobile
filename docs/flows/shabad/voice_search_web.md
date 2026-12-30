# Voice Search on the Website

The website has no local Gurbani database, so before 2026-12-30 a spoken Tukk was reduced to first
letters and sent to BaniDB: one wrong or extra word gave wrong letters and random Shabads. Safari
also heard little, because `speech_to_text`'s web plugin always listened in continuous mode (Safari
is unreliable there), never marked a result final and asked for one guess only.

Now the website matches spoken Tukks the same way the app does
([voice_search_matching.md](voice_search_matching.md)), from a small file, and uses its own Web
Speech code. The Play Store app is unchanged.

## 1. Pipeline

```
Mic tap ──► VoiceSearchNotifier._startWeb (voice_search_provider.dart)
   │          Chrome/Edge: pa-IN, continuous (hears a sung Tukk through its pauses)
   │          Safari / iPhone / iPad: hi-IN, one stretch of speech (not continuous),
   │                                  Devanagari → Gurmukhi in sanitizeTranscript
   │          WebSpeechRecognizer (data/web_speech_recognizer_web.dart): own Web Speech code,
   │          up to 3 guesses (maxAlternatives), final results
   │          + starts the voice index download (WebVoiceSearch.warmUp) while the user speaks
   ▼
End of speech
   Chrome: 2.5 s after the last new word → stop → final result → search
   Safari: its final result → search at once
   Nothing heard 8 s after the microphone started (12 s if it never reports a start) → "Didn't catch that"
   25 s at most; tapping the mic = done; ✕ = cancel
   ▼
SearchViewModel.voiceSearch (web, Gurmukhi words)
   WebVoiceSearch.search (data/web_voice_search.dart)
     WebVoiceIndex (data/web_voice_index.dart): 3-letter index built in the browser
     → ~200 candidates (VoiceCandidates) → VoiceScorer (each Tukk also joined with the next one)
     → top 100 results (AppBar shows "(Voice)"); best guess + other guesses, each Tukk keeps its best score
   English (Roman) words, or the file could not be loaded → first-letter search via BaniDB (as before)
```

Tapping a result opens the Shabad from BaniDB at that Tukk (verse IDs in the file = BaniDB IDs).

## 2. The file

`web_data/voice_index_v1.txt.gz` (v1 = `VoiceText.version`), ~3 MB gzip, 133,170 Tukks (no headings).
Built from `shabads_offline.sqlite` by:

```bash
dart run bin/build_web_voice_index.dart      # writes the file, then checks it with real transcripts
```

The check runs the recognizer transcripts of `bin/check_voice_index.dart` through the file exactly as
the website does: 2026-12-30: 20/23 at #1, the same three at #2/#4 as the app.

Format (UTF-8, tab separated): header `GVI 1 <VoiceText.version>`; `S`/`W`/`R` lines = source, writer,
raag names; `A` = Amrit Keertan Shabad IDs; then one line per Tukk: id, Shabad id, source, Ang,
writer id, raag id, Gurmukhi. The folded text (`VoiceText.fold`) and the 3-letter index are made in the
browser (~2 s on a Mac, Chrome; longer on a phone, once per visit).

## 3. Hosting (free)

The file is in this public GitHub repo and is read through:
1. jsDelivr CDN: `https://cdn.jsdelivr.net/gh/HackerPreetSingh/gurbani-void-search-mobile@<commit>/web_data/voice_index_v1.txt.gz`
2. raw GitHub (fallback): `https://raw.githubusercontent.com/HackerPreetSingh/gurbani-void-search-mobile/<commit>/web_data/...`

Both send `Access-Control-Allow-Origin: *`; GitHub Releases does not (a browser on another site can't
read it), and Vercel is near its free limit. The address is pinned to a commit
(`AppConstants.webVoiceIndexCommit`), so a browser can keep the file in its cache for good. The file is
unpacked by the browser (`DecompressionStream`: Chrome 80+, Safari 16.4+); older browsers use the
first-letter search.

**New file** (after Gurbani text in the database changes, or a new `VoiceText.version`):
1. `dart run bin/build_web_voice_index.dart`, commit the file.
2. Put that commit's hash in `AppConstants.webVoiceIndexCommit`, commit.
3. Push **before** deploying the website (jsDelivr only serves pushed commits).

Test without pushing: serve `web_data/` locally with a CORS header and build or run with
`--dart-define=WEB_VOICE_INDEX_URL=http://127.0.0.1:8098/voice_index_v1.txt.gz`.

## 4. Tests

* `test/features/search/data/web_voice_index_test.dart`: file reading, matching, source filter, two-Tukk
  match, alternates, second address, retry after a failed download, joining the browser's results.
* 2026-12-30, Chrome (release + debug build, 420 px and 1280 px), Tukks read by the Mac's Hindi voice
  into the microphone: 6/6 at #1 (Japji/SGGS, Dasam Bani, Sukhmani; one only through an alternate
  guess). Search 50-90 ms (release), building the index ~2 s (release) / ~3 s (debug).
* Safari could not be automated on this Mac (Develop → "Allow remote automation" is off).
