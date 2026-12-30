# Large system text (font scale 2.0): layout rules

Rule (user, 2026-12-27): **never change text sizes.** When a text next to a button would get fewer
than about **12 letters per line**, the button goes **below** the text (icon on top, text over the full
width, button under it). At normal text size nothing changes.

## Shared helpers: `lib/core/widgets/big_text_layout.dart`
- `roomForLetters(context, letters: 12, fontSize: 14)`: width of 12 average letters at the current
  system text size (measured with a `TextPainter`); `fitsBeside(context, room)`.
- `AdaptiveActionRow(leading:, content:, action:)`: lays out exactly like
  `Row([leading, SizedBox(leadingGap), Expanded(content), SizedBox(actionGap), action])` (all centred);
  measures the action at the current text size and stacks when the room left is too small.
  `stackedActionAlignment` (end by default, start for the Tracker badge), `letterFontSize`.
  Its intrinsic sizes use the children's intrinsics, not their dry layout (SegmentedButton fails in a
  dry layout, and AlertDialog asks for these sizes).
- `AdaptiveSwitchListTile`: a plain `SwitchListTile` when the text fits; else icon on top, text, switch below.
  Its limit is **22 letters** (`minLetters`), not 12 (user's wish 2026-12-30: About's Night Mode / Daily Path
  reminders / Offline Voice rows showed 2-3 words per line at font scale 2.0). At normal size nothing changes.
- `WrapRow`: two short texts side by side (spaceBetween / spaceAround / center) that wrap to the
  next line instead of overflowing. `spacing` = the old `SizedBox` gap, so normal text looks the same.
- Tests: `test/core/big_text_layout_test.dart`.

## Where it is used
- Settings (About → ⚙): Night Mode / Daily Path reminders / Offline Voice switches; About: Feature Guide title + EN/ਪੰਜਾਬੀ switch, download sheet title (wraps).
- Gear dialog (`display_settings_dialog.dart`, `gurbani_settings_control.dart`): "Gurbani Text" +
  Normal/Bold, each text row (- size + and switch below the name); Maryada and Teeka dropdowns grow
  with the text (`itemHeight` null only with large text, 48 at normal size).
- Tracker: card title + type badge, progress / trend rows (`WrapRow`), details summary card,
  history entries (amount and buttons below the time), Update Progress sheet (Maala / Raw Units fields
  one below the other).
- Collections: the two tab names scroll instead of being cut off; "Add to Prakaran" Back / Create & Add
  buttons (`OverflowBar`).
- Search: keyboard drawer header grows instead of overflowing (same look as `DrawerHeader`).

## Fixed later (user OK 2026-12-27, `feature/gurbani-visibility`)
- Gear dialog at normal size: "SGPC / Darbar Sahib (Default)" was cut (2 lines in a 48 px item) on
  narrow phones. The dropdown items now always grow with their text (`itemHeight: null`, still at
  least 48); one-line names look the same as before.

- About "Gurbani Databases (offline)" card (user's wish 2026-12-30, `fix/download-card-layout`): on the
  user's SM-S741B the text beside "Download again" showed 1-2 words per line (12 letters at 14 px is too
  little for a long text, and Bold is wider). The card no longer uses `AdaptiveActionRow`: title beside
  the icon, the text over the full width and the button **always below** it (same look as the Backup card).

## Testing
`adb shell settings put system font_scale 2.0` (back to 1.0 afterwards); check About, gear dialog
(Shabad and Bani), Tracker (list, details, history, Update Progress), Collections, keyboard drawer.
