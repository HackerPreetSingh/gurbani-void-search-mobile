# Flow: Bani Navigation ("Jump to")

Every Bani (including Sukhmani Sahib) is one scrolling list with a "Jump to" list of
its sections and Pauris. Sukhmani Sahib's old page-per-Ashtapadi view and arrows were
removed (2026-12-18).

## 1. Where the list comes from (no DB change)
`buildBaniOutline` (`lib/features/search/bani/domain/bani_outline.dart`) reads the Nitnem DB
columns of the verses on screen (after the Maryada filter):
- `bani_verses.header` 2 = section heading (ਸਲੋਕੁ, ਅਸਟਪਦੀ, ਪਉੜੀ, Raag titles, Chhand names);
  header 1 = Mangal (ੴ…), which starts the next part.
- `bani_verses.paragraph` = BaniDB's Pauri/stanza grouping; a stanza also ends at a line
  closing with ॥N॥ (Jaap Sahib's paragraphs hold whole Chhand blocks → now 199 Chhands).
- Stanza number = the ॥N॥ of its last line; label = its first line.
- Clean-ups: a heading with no stanza joins the next part; a repeated one-stanza heading
  that leads into another repeated heading joins it (Sukhmani: ਸਲੋਕੁ + ਅਸਟਪਦੀ = one
  Ashtapadi, 24 in all; Vaars: Saloks + ਪਉੜੀ = one Pauri); titles repeated 5+ times are
  numbered (ਅਸਟਪਦੀ ੧…੨੪).

## 2. Screen (`BaniScreen`)
- List icon (app bar) or the section name in the title → `showBaniJumpSheet`
  (`widgets/bani_jump_sheet.dart`). Banis with more than 6 sections start folded (tap a
  section to jump, its arrow to see its Pauris); others show all Pauris.
- The title shows the section at the top of the screen (`ListController.visibleRange`).
- The list is `SuperSliverList` (package `super_sliver_list`), so jumping to a row that is not
  built yet works, also for the searched line (`highlightVerseId`).
- Everything derived from the verses (outline, Salok colours, Jaap paragraph rows) is built once
  per load/Maryada change (`_Prepared`), not on every frame; no GlobalKey per verse.

## 3. Sukhmani Sahib
- Saloks are coloured dark blue (from a ਸਲੋਕੁ heading up to the next ਅਸਟਪਦੀ heading).
- Reopens at the last Ashtapadi read (settings key `sukhmani_ashtapadi_index`, saved on jump
  and on leaving; same index meaning as before, so old saved values still work).

## 4. Banis home page: Bani names in Gurmukhi or English
- "ਪੰ | EN" in the app bar of the Banis tab (this page only; Bani screens keep their Gurmukhi titles).
  Saved as `banis_names_english` (`BanisNamesEnglishNotifier` in `nitnem_screen.dart`).
- English names: `lib/features/search/domain/bani_names_en.dart` (usual names written by hand for every
  Bani of the Nitnem DB, e.g. Japji Sahib, Rehras Sahib; any new Bani from a later DB gets its `name_en`
  tidied, e.g. "dhukh bha(n)janee" -> "Dhukh Bhanjanee").
- The group headers stay Gurmukhi with the English group name under them.

## Tests
`test/features/search/domain/bani_names_en_test.dart` (every Bani of the real Nitnem DB has an English name)
and `test/features/bani/bani_outline_test.dart` (outline rules + real DB: 24 Ashtapadis, Japji
Pauris) and `bani_jump_widget_test.dart` (real Sukhmani Sahib: Jump to Ashtapadi 20). The real-DB
tests are skipped when `assets/database/nitnem_offline.sqlite` is missing.
