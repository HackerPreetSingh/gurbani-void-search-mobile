# Detailed Flow: Shabad Search Engine

This document provides a comprehensive, step-by-step breakdown of how a user searches for a Gurbani line (Tukk) in **Gurbani Sagar**, from keypress input to SQLite database query execution and UI rendering.

---

## 1. User Input & Keyboard Interaction
* **Screen**: `SearchScreen` (`lib/features/search/presentation/search_screen.dart`).
* **Input Field**: A custom styled `TextField` with `readOnly: true`, `showCursor: true`, and `enableInteractiveSelection: true`.
* **Custom Keyboard Activation**: System soft keyboard is blocked. Tapping the search text box opens `CustomKeyboard` (`lib/features/search/presentation/widgets/custom_keyboard.dart`).
* **Key Press Handling**: Tapping any key on the custom keyboard appends the character directly to `searchQueryProvider`.

---

## 2. Query Normalization (`GurmukhiProcessor`)
Located in `lib/features/search/domain/services/gurmukhi_processor.dart`:

1. **Character Cleaning**: Non-Gurmukhi symbols, brackets, quotes, and Dandas (`॥`) are stripped out.
2. **Combining Matras Stripped**: Extracting `runes.first` of sanitized tokens strips all combining Matras (`ਿ`, `ੀ`, `ੁ`, `ੂ`, `ੇ`, `ੈ`, `ੋ`, `ੌ`, `ੰ`, `ੱ`, `ਂ`).
3. **Independent Vowel Bearer Equivalence (`cleanGurmukhiRune`)**:
   * **`ੲ` Family**: `ਏ`, `ਇ`, `ਈ` $\rightarrow$ **`ੲ`** (U+0A72)
   * **`ੳ` Family**: `ਓ`, `ਉ`, `ਊ` $\rightarrow$ **`ੳ`** (U+0A73)
   * **`ਅ` Family**: `ਆ`, `ਐ`, `ਔ` $\rightarrow$ **`ਅ`** (U+0A05)
4. **Nukta Consonant Normalization**:
   * `ਖ਼` $\rightarrow$ `ਖ`, `ਗ਼` $\rightarrow$ `ਗ`, `ਜ਼` $\rightarrow$ `ਜ`, `ਫ਼` $\rightarrow$ `ਫ`, `ਲ਼` $\rightarrow$ `ਲ`.

---

## 3. Search Engine Execution Pipeline
Located in `SqlitePunjabiSearchRepository` (`lib/features/search/data/sqlite_punjabi_search_repository.dart`):

```
User Query Input (e.g. "ਕਕਦਪੲਨ" or "kkdpen")
  │
  ├──► IF Punjabi Query (!isRoman):
  │      1. Extract Clean Gurmukhi Query: paQuery = GurmukhiProcessor.extractPunjabiInitials(raw)
  │      2. Query initials_pa GLOB '$paQuery*' (Prefix Match -> RANK #1 TOP SPOT; uses the column index)
  │         -> shown at once ("quick results"), the rest is added when ready
  │      3. Query initials_pa LIKE '%$paQuery%' (Substring Match -> RANK #2; contains index)
  │      4. Query first_letter_str ASCII codes (Fallback)
  │
  └──► IF English Query (isRoman):
         1. Generate Phonetic Variations: ["kkdpen", "kkdpin", ...]
         2. Combined Prefix Query: WHERE (initials_en GLOB 'kkdpen*' OR initials_en GLOB 'kkdpin*') -> RANK #1 TOP SPOT
            -> shown at once ("quick results")
         3. Combined Substring Query: WHERE (initials_en LIKE '%kkdpen%' OR initials_en LIKE '%kkdpin%') (contains index)
         4. Query first_letter_str ASCII codes (Fallback)
```

### Speed (2026-12-22)
* **Typing delay**: a search starts 200 ms after the last key (`search_view_model.dart`); a newer search
  cancels the older one between steps (`CancelToken`), so it never waits behind stale queries.
* **Quick results**: after the "starts with" step, `onQuickResults` shows those results at once; the
  full list (same order, more Tukks) replaces them when ready. If "starts with" finds nothing, the
  spinner stays until the full list is ready (never a false "No results").
* **Both databases at once**: `LocalSearchDataSource.search` queries the Shabad and Nitnem
  databases in parallel.
* **Contains index**: the "anywhere in the Tukk" conditions (`contains: true`: initials_pa,
  initials_en, first_letter_str LIKE '%…%') run as `id IN (SELECT rowid FROM verses_fts WHERE …)`.
  `verses_fts` is an FTS5 trigram table over those three columns (`lib/core/database/contains_index.dart`),
  built by `bin/add_search_index.dart` in every `tool/upload_db.sh` build (it checks hundreds of
  patterns: index = plain search). Same Tukks, same order; ~45 ms -> ~1 ms per query (Mac).
  Databases without it (older downloads) use the plain LIKE automatically. The app's SQLite
  (package `sqlite3`, SQLite 3.53 with FTS5) supports it on Android, iOS and macOS; the web uses BaniDB.
* Test: `test/features/search/data/contains_index_test.dart`.

---

## 4. Result Processing & Rank Prioritization
* **Deduplication**: Results are merged into an order-preserving `Map<int, Map<String, dynamic>>` deduplicated by Verse ID (`id`).
* **Rank #1 Prioritization**: Lines whose initials start with the query (`initials_pa LIKE 'paQuery%'` or `initials_en LIKE 'v%'`) appear at the **#1 top spot** above middle-of-line matches.
* **Corpus Filtering**: `SearchResponseProcessor` (`lib/features/search/domain/services/search_response_processor.dart`) filters duplicates and formats result cards.

---

## 5. UI Rendering & Shabad Opening
* Up to 500 local search results are displayed in a clean `ListView.builder`.
* Tapping any result card:
  1. Saves the query to search history (`search_history` table in SQLite).
  2. Navigates to `ShabadScreen` (`lib/features/search/shabad/presentation/shabad_screen.dart`) displaying the full Shabad.
  3. Scrolls to and highlights the selected verse line.
