# Gurbani visibility: Gurmukhi switch, pinch for all texts, Hindi Vishrams

Branch `feature/gurbani-visibility` (2026-12-27).

## Gurmukhi (Punjabi) Tukk switch
- Gear dialog (`display_settings_dialog.dart`): "Gurmukhi" now has a switch next to its size.
  Field `DisplaySettings.showGurmukhi` (default on; saved in the same JSON, old saves = on).
  Shabads and Banis separately; Hukamnama and the SGGS Ang screen follow the Shabad settings.
- "Gurbani texts" = Gurmukhi, Hindi transliteration (`showHindi`), English transliteration
  (`showTransliteration`). Meanings and Urdu do not count. At least one stays on: the switch of
  the last one is greyed out (faded) with the note "At least one of Gurmukhi, Hindi or English
  transliteration stays on." (`gurbaniTextsOn`). A save with all three off loads with Gurmukhi on.
- Gurmukhi off: Larivaar switch greyed out ("Only with Gurmukhi on."). The transliterations are
  the Tukk: long press on them = "Copy Tukk" (copies the shown transliterations). Share > Copy
  takes the shown transliterations too (Hindi, then English per Tukk; blank line between Tukks
  when both are on). Share as image = the screen, as before. Search results unchanged.
- A Tukk without the shown transliteration keeps its Gurmukhi (never an empty Tukk):
  `VerseText.showsGurmukhi`.
- Jaap Sahib paragraph view with Gurmukhi off: one paragraph in Hindi, one in English
  transliteration (whichever are on), in `bani_paragraph_view.dart`.
- Gurmukhi on: Copy is Gurmukhi only, exactly as before.

## Pinch to zoom: all visible texts
- `PinchToZoomWrapper(settings:, onChanged:)`; the rule is `DisplaySettings.zoomedFrom(start, scale)`.
- At the start of the gesture every size is remembered; each visible text gets
  `start size x scale`, kept within its own limits: Gurmukhi 12-80, others 12-60
  (`minFontSize`, `maxFontSizeGurmukhi`, `maxFontSize`; the gear's - / + use the same limits).
  A text at its limit stops; the others keep growing / shrinking. Hidden texts keep their size.
- Shared sizes: `fontSizeEnglish` = English + Urdu transliteration, `fontSizeMeaning` = English
  meaning + Spanish.
- Tests: `test/features/shared/verse_text_test.dart`, `test/features/shared/pinch_to_zoom_test.dart`.

## Gear dialog dropdowns (user OK 2026-12-27)
Dropdown items grow when a name needs two lines (`itemHeight: null`), so
"SGPC / Darbar Sahib (Default)" is no longer cut at normal text size on narrow phones.

## Hindi Vishrams (built after the user's OK, 2026-12-27)
The Hindi transliteration gets the same Vishram colours as its Gurmukhi Tukk (orange = long,
green = short), at the same word positions, when Pauses (Vishrams) is on:
`VishramService.buildTransliterationText` (used in `gurbani_verse_view.dart` and the Jaap Sahib
Hindi paragraph). If a Tukk's Hindi has a different word count than the Gurmukhi, it stays plain.
Test: `test/features/shared/hindi_vishram_test.dart`.

Check script: `dart run bin/check_hindi_vishram.dart` (read-only, both DBs). Result 2026-12-27:
- Shabads DB: 138,510 Tukks, 58,150 with Vishrams, all have Hindi transliteration;
  **58,150 / 58,150 (100%)** have the same number of words in Hindi and Gurmukhi, all Vishram
  positions in range.
- Nitnem DB: 25,697 Tukks, 20,311 with Vishrams: **20,311 / 20,311 (100%)** match.
- So the Gurmukhi word positions can be used for the Hindi transliteration as they are
  (same colours; Tukks that don't match would be skipped, but there are none today).
  English transliteration pauses: left out (agreed).

## Known (older, not from this branch)
Web: the last settings change before a page reload can be lost (seen with Punjabi Meaning too).
