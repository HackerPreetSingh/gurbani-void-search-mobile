# Voice Search Matching (Milestone 1)

How a spoken Gurbani line is matched to the database, why this method was chosen,
and how to fall back if it ever misbehaves.

## 1. Pipeline

```
Mic ──► speech_to_text
          Android: Punjabi (pa-IN) → Gurmukhi text
          iOS/macOS: Apple has no Punjabi model → Hindi (hi-IN) → DevanagariToGurmukhi
   ▼
VoiceSearchNotifier (presentation/providers/voice_search_provider.dart)
   partial words → "Listening..." banner only
   final result  → SearchViewModel.voiceSearch(text)   (once per session)
   ▼
VoiceSearchRepository (data/voice_search_repository.dart)   — offline, no BaniDB fallback
   1. VoiceText.fold          clean the transcript (same code that built the index)
   2. VoiceCandidates.select  3-letter chunks → voice_trigrams table → ~200 candidate lines
   3. VoiceScorer.score       word-by-word fuzzy ranking of the candidates
   4. top 20 rows → SearchResultMapper → results list (AppBar shows "(Voice)")
```

Typed search (custom keyboard, first letters) is **unchanged**.

### Recognizer accuracy aids

* **Alternates (all platforms):** the recognizer's other guesses (up to 3) are matched too;
  each line keeps its best score (`VoiceSearchRepository.search(alternates:)`).
* **Apple Hindi sessions only:** `contextualPhrases` = ~100 common Gurbani words in
  Devanagari (`voice_hints.dart`, from `verses.transliteration_hi` frequencies) and
  `ListenMode.dictation`. Android (Punjabi) is unchanged.
* **Offline on Android:** Google's recognizer has no offline Punjabi (checked on two
  phones: `supported: false`), so offline voice search is Whisper
  ([voice_search_whisper.md](voice_search_whisper.md)). `MainActivity.kt` channel
  `gurbani/offline_speech` only answers `isOnline` (`OfflineSpeechService`): without
  internet the app uses Whisper if its model is downloaded, else it points to
  About → Offline Voice Search → Download. (The earlier "download Google offline
  Punjabi" prompt was removed: it could never succeed.)
* **Website:** same matching from a small downloaded file, own Web Speech code:
  [voice_search_web.md](voice_search_web.md).
* **No voice index (an older downloaded DB, or the website's file could not load):** the
  transcript is reduced to folded first letters (`GurmukhiProcessor.extractPunjabiInitials`)
  and sent through the normal search (local index or BaniDB API), since a full sentence
  matches nothing there.
* **Offline on macOS/iOS:** Apple's Hindi model is online-only unless the device has the
  Hindi dictation asset (System Settings → Keyboard → Dictation → Languages). With the
  asset installed, Apple falls back to on-device recognition when offline.

## 2. Cleanup rules (`VoiceText.fold`)

Applied identically to the database (at build time) and to the transcript (at search time).
Vowels are **kept**; only spellings of the same sound are merged:

| Rule | Example |
|---|---|
| Drop dandas, verse numbers, punctuation | `ਸਚੁ ॥੧॥` → `ਸਚ` |
| Drop silent word-final lagaan (ੁ ਿ) | `ਦਾਨੁ` → `ਦਾਨ`, `ਸਤਿ` → `ਸਤ` |
| Drop ੰ ਂ ੱ ੍ ਼ | `ਇੱਕ` → `ਇਕ`, `ਪ੍ਰਭ` → `ਪਰਭ` |
| Nukta letters → base | `ਸ਼` → `ਸ` |
| `ਣ` → `ਨ`, `ੀ` → `ਿ`, `ੂ` → `ੁ`, `ਈ` → `ਇ`, `ਊ` → `ਉ` | `ਸਰਣਾਈ` → `ਸਰਨਾਇ` |

Changing any rule requires bumping `VoiceText.version` and rebuilding the index.

## 3. Scoring (`VoiceScorer.score`)

`alignScore + 0.5 × semiScore + 0.1 × lenRatio`

* **alignScore** — query words aligned in order to line words; each pair scored by edit
  similarity; penalties for missed/extra words; merge/split allowed (`ਬਰਮੋਹਿ` = `ਬਰੁ ਮੋਹਿ`);
  leading/trailing line words are free, so half a line still matches.
* **semiScore** — letter-level edit distance of the query against the best-matching part of the line.
* **lenRatio** — small bonus for similar length (prefers the exact line over a longer one).

Candidate stage (`VoiceCandidates`): score = `hits/q + 0.3 × 2·hits/(q + lineChunks)`, top 200.

## 4. Precomputed data (additive, built by `bin/build_voice_index.dart`)

| Object | Content |
|---|---|
| `verses.voice_key` (new column) | folded Gurmukhi of each line |
| `voice_trigrams` (new table) | `code INTEGER PK`, `ids BLOB` (Int32 LE verse ids) |
| `voice_blobs` (new table) | `tri_counts`: Uint16 LE per verse id |
| `db_meta` (new table) | `voice_index_version`, `voice_index_built_at` |

No existing column or row is modified (verified: 0 differing rows across all original
columns of `verses`, `shabads`, `sources`, `writers`, `raags`). DB size 215.3 MB → 243.6 MB.

```bash
dart run bin/build_voice_index.dart     # after bin/sync_shabads.dart, before uploading the DB
dart run bin/check_voice_index.dart     # real transcripts → rank of the correct line
```

## 5. Why this method (benchmark, 2026-12-12)

Full database (137,449 lines), Apple M4 (a phone is ~3–5× slower).

| Method | Real transcripts #1 | Harsh synthetic #1 | Partial (3–5 words) #1 | Time / search |
|---|---|---|---|---|
| Initials (old) | 56% | 67.5% | 30.3% | 4 ms |
| Brute-force fuzzy, whole line | 63% | 100%* | 48%* | 212–315 ms |
| Brute-force fuzzy, partial | 100% | 99%* | 91%* | 254–360 ms |
| Word index + rerank | 94% | 99.3% | 91.0% | 12 ms |
| **3-letter index + rerank (chosen)** | **100%** | **99.5%** | **91.8%** | **13 ms** |
| `fuzzywuzzy` ratio / partialRatio | 69% / 75% | — | — | 246 ms / 1.5 s |
| `fuzzy` (Fuse.js port) | 75% | — | — | 2.5 s |
| `fuzzy_bolt` | — | — | — | > 7 s (stopped) |
| `fuzzy_search_engine` | 94% | — | — | 16 ms (p95 104 ms) |

\* brute force measured on 100 queries per set. In-app check after building the index:
17/17 real transcripts at #1, median 6 ms on the Mac including SQLite reads.

## 6. Fallbacks (if the fuzzy path misbehaves)

1. **Switch off:** `AppConstants.useFuzzyVoiceSearch = false` → voice transcripts go through
   the old initials search (the code path is untouched).
2. **Automatic:** if the downloaded DB has no `db_meta.voice_index_version` matching
   `VoiceText.version`, voice search silently uses the initials search.
3. **Alternative methods** (from the benchmark): word-vocabulary index + same rerank
   (4 MB, 94% on real transcripts) or `fuzzy_search_engine` (94%, in-memory index).
4. **Revert the DB:** the original file is in Git LFS history (`git checkout <commit> -- assets/database/shabads_offline.sqlite`).
