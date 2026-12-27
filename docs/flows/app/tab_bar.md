# Main tabs: order, scrolling bottom bar, hints

Files: `lib/app/shell/tab_order.dart`, `lib/app/shell/app_shell.dart` (`_ScrollableBar`),
settings keys in `lib/features/settings/data/sources/settings_data_source.dart`.

## Order
- Default: **Search, Banis, Tracker, Calendar, Hukamnama, About** (`defaultTabOrder`).
- Press and hold a tab and drag it onto another tab to move it (bottom bar and side rail).
  Saved as `tab_order` (list of paths).
- `tab_order_version` (now `tabOrderVersion = 1`): if the saved version is older (or missing),
  the saved order is replaced by the default **once** and the version is saved. After that the
  user's own order is kept. To give everyone a new default again: change `defaultTabOrder` and
  raise `tabOrderVersion`. Logic: `tabOrderFor()`, tests in `test/app/tab_order_test.dart`.
- A tab added in an update goes to the end of a saved order (`resolveTabOrder`).

## Bottom bar (phones, windows narrower than 840)
- Icons and labels keep their normal size, one line each. Never shrink them.
- When the tabs don't fit, the bar scrolls sideways (finger, or mouse drag on the web);
  the selected tab is kept in view. At a cold start the first frame can have width 0: the
  scroll to the selected tab waits for the real width.
- **Edge hint (always):** a side with hidden tabs gets a soft fade and a small arrow (‹ / ›).
  Tap = scroll about one screen that way; a swipe that starts on the arrow moves the bar too.
  Nothing is shown when all tabs fit.
- **Slide hint (once):** after the welcome screen (~5.5 s) and after the first-start questions are
  over (`startQuestionsDone` in `daily_reminders_notifier.dart`: the reminders question, Android's
  notification permission window and the note after it), and once only the app has been showing
  for 1.5 s (no dialog; a system permission window makes the app 'inactive'), if tabs are hidden
  the bar slides to them and back, with the note "Swipe the bar for more tabs". Saved as `tab_hint_shown`; if all
  tabs fit, nothing is saved and it is tried again next start.

## Wide windows (840 and wider)
Side rail with all tabs; no arrows or hints needed.

## Testing
Emulator debug + font scale 2.0 (`adb shell settings put system font_scale 2.0`, back to 1.0),
web narrow + wide. To see the slide hint again: remove `tab_hint_shown` from `app_metadata`
in `user_tracker.sqlite` (or use a fresh browser profile on the web).
