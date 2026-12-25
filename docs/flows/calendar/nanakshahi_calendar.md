# Calendar tab (Nanakshahi, SGPC Jantri)

## What the user sees
- 6th main tab **Calendar** (after Hukamnama; users with a saved tab order get it at the end).
- Opens at **Today**: Gregorian date, Nanakshahi date ("੧੧ ਪੋਹ ੫੫੮ · 11 Poh 558"), today's occasions
  and the next 3 ("In 2 days · Mon 28 Dec"). Above it the earlier months, below it the later ones.
- Each Nanakshahi month (Chet .. Phagun): date range, Sangrand, Puranmashi, Masya, a week grid
  (Gurmukhi day number + Gregorian day; coloured = occasion, filled dot = Puranmashi, ring = Masya,
  border = today; tap a day for its details), then the month's occasions (Gurmukhi as in the
  Jantri + English, both dates). Past ones are faded.
- Colours: Gurpurab orange, historic day navy, Bhagat Sahiban green, other (Sarkari) grey.
- Bell (phones only, not on the web): **Off** (default) / **Gurpurabs only** / **Gurpurabs, historic
  days and Bhagat Sahiban**. One notification at 7 am on the 2 days before and on the day itself
  (e.g. 26, 27, 28 Dec for Chhote Sahibzade, 13 Poh = 28 Dec 2026). Several occasions close
  together = one notification listing all. "Other" days never ring. Tapping opens the Calendar tab.

## Data
- Source: SGPC Jantri PDF (sgpc.net home page, "Jantri Nanakshahi"). Scanned images, no text:
  typed into `tool/calendar/sammat_<n>.txt` (one file per Sammat; format in `tool/calendar/README.md`).
  Sammat 558 typed 2026-12-25 from `https://sgpc.net/storage/2026/03/JANTRI_2026-1-1.pdf`
  (116 occasions; digits checked on enlarged crops; key dates checked: Guru Nanak Dev Ji 24 Nov,
  Bandi Chhor 8 Nov, Chhote Sahibzade 28 Dec, Guru Gobind Singh Ji 15 Jan 2027).
- `bin/build_calendar.dart` checks the files, computes dates, writes `tool/calendar/nanakshahi_calendar.json`
  (uploaded), `lib/features/calendar/data/calendar_builtin.g.dart` (inside the app, no pubspec change)
  and `temp/calendar/review_sammat_<n>.md`. Version = online + 1 when changed.
- `tool/upload_db.sh 10`: build, then asks "Upload? (y/n)", then uploads to GitHub Releases + Vercel
  (`upload_db.mjs` menu item 7, file `nanakshahi_calendar.json`).
- App: `CalendarRepository` uses the newer of built-in / saved copy (key `nanakshahi_calendar_json`
  in user_tracker app_metadata), checks online once per app run (the web asks Vercel only: browsers
  block GitHub release downloads); a newer version is saved and the reminders are scheduled again.
- Screen speed: a lazy list (`SuperSliverList`, only the months on screen are built; the Today button
  uses `ListController.animateToItem`), Scrollbar with its own controller, `NanakshahiCalendar` keeps
  occasions per day / per month (computed once), plain day boxes (no Material/InkWell, one text each).

## Reminders (code)
- `domain/calendar_reminders.dart` (`CalendarReminders.plan`: pure, tested), `data/calendar_reminder_scheduler.dart`
  (ids 8000-8044, channel `calendar_reminders`, uses the daily reminders' init/permission/time zone),
  `presentation/calendar_reminders_notifier.dart` (keys `calendar_reminders`, `calendar_reminders_scheduled_on`;
  45 days ahead, topped up at app start at most once a day: `startCalendarReminders` in `gurbani_search_app.dart`).
- Like the daily reminders, they stop if the app is not opened for 45 days.

## Every March
See `tool/calendar/README.md` (new `sammat_<n+1>.txt`, `./tool/upload_db.sh 10`, commit).
