# Nanakshahi calendar (SGPC Jantri)

The app's Calendar tab and its reminders use the **SGPC Nanakshahi Jantri** (Sri Akal Takht Sahib /
SGPC version). Many dates move every year, so a new year is added every March.

## Every March (new Sammat)
1. Get the new Jantri PDF from <https://sgpc.net> (home page link "Jantri Nanakshahi <year>").
   It is a scanned PDF (no text), so it is typed in by hand (ask the coding assistant).
2. Copy the last `sammat_<n>.txt` to `sammat_<n+1>.txt` and change everything:
   - `sammat`, `source` (PDF link), `end` (last day of Phagun = day before the next Chet Sangrand).
   - one `month` line per month: Gurmukhi month name, first day (Sangrand date from the month
     page header), Masya and Puranmashi day numbers (from the same header; two Masyas: `01,30`).
   - under each month its occasions, from the month page's lists:
     `G` Gurpurab, `I` Itihasik Dihara, `B` Bhagat Sahiban, `O` Sarkari chhutti / other day.
     `G 04 | <Gurmukhi name as in the Jantri> | <English name>`. Several days: `I 21-22 | ...`.
     The English name may be left out if the same Gurmukhi name has one in another year's file.
3. `./tool/upload_db.sh 10`: checks the files (12 months, 29-32 days each, no gaps between months
   or years, day numbers fit), computes the Gregorian dates, writes a review list
   `temp/calendar/review_sammat_<n>.md`, then uploads after "Upload? (y/n)".
   Check the review list against the Jantri before answering y.
4. Commit `tool/calendar/` and `lib/features/calendar/data/calendar_builtin.g.dart`
   (new installs start with it). Phones download the new version on their own.

Only `bin/build_calendar.dart` (no upload): `dart run bin/build_calendar.dart`.
Older years may stay (the app shows every year in the file).
