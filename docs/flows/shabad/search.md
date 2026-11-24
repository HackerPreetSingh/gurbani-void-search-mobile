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
  │      2. Query initials_pa LIKE '$paQuery%' (Prefix Match -> RANK #1 TOP SPOT)
  │      3. Query initials_pa LIKE '%$paQuery%' (Substring Match -> RANK #2)
  │      4. Query first_letter_str ASCII codes (Fallback)
  │
  └──► IF English Query (isRoman):
         1. Generate Phonetic Variations: ["kkdpen", "kkdpin", ...]
         2. Combined Prefix Query: WHERE (initials_en LIKE 'kkdpen%' OR initials_en LIKE 'kkdpin%') -> RANK #1 TOP SPOT
         3. Combined Substring Query: WHERE (initials_en LIKE '%kkdpen%' OR initials_en LIKE '%kkdpin%')
         4. Query first_letter_str ASCII codes (Fallback)
```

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
