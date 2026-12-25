# Bug Analysis Report — Gurbani Sagar (2026-12-23)

Branch: `feature/whisper-voice`

## Automated Verification Commands & Results

1. **`flutter analyze`**
   - Result: `No issues found!` (0 errors, 0 warnings)
2. **`flutter test`**
   - Result: `All tests passed!` (73 tests passed)
3. **`git checkout -- assets/database/nitnem_offline.sqlite`**
   - Executed after `flutter test` to ensure offline database integrity.

---

## Detailed Bug List (Sorted by Severity)

### High Severity (Crash or Data Loss)

#### 1. Date Picker Crash on Offline Fallback
- **File:** `lib/features/hukamnama/presentation/hukamnama_screen.dart:110` (and lines 47, 60)
- **What Goes Wrong:** `_pickDay` passes `lastDate: latest.entry.date` to `showDatePicker`. When offline or when the saved offline Hukamnama date (e.g. 3 days ago) is older than the current date key `_dayKey` (e.g. today's date), `initialDate` becomes greater than `lastDate`. Flutter's `showDatePicker` throws `AssertionError: initialDate must be on or before lastDate`, causing a screen crash. Furthermore, using `latest.entry.date` as `lastDate` prevents users from selecting any date newer than the offline cache even after reconnecting.
- **How to Reproduce:**
  - **Platform:** Android, iOS, Web
  - **Steps:**
    1. Open the Hukamnama tab online on today's date (e.g. Dec 23).
    2. Disconnect from internet and reload the app so `latest` resolves to an older offline saved date (e.g. Dec 20).
    3. Tap the date selector bar at the top of the Hukamnama screen.
    4. `_pickDay` is called with `initialDate = 2026-12-23` and `lastDate = 2026-12-20`, throwing an `AssertionError` crash.
- **Fix:** Set `lastDate` in `showDatePicker` to `DateTime.now()` (or the maximum of `DateTime.now()` and `newest`), and clamp `initialDate` so it is never greater than `lastDate`.

---

### Medium Severity (Wrong Behaviour)

#### 2. Unhandled Exception During Pre-load `await` Suppresses Navigation
- **Files:** `lib/features/search/presentation/search_screen.dart:337` & `lib/features/search/presentation/nitnem_screen.dart:173`
- **What Goes Wrong:** Tapping a search result or Nitnem Bani awaits the details provider (`await ref.read(shabadDetailsProvider(...).future)` / `await ref.read(baniDetailsProvider(...).future)`) directly inside the `onTap` callback without a `try/catch` block. If fetching the details throws an error (e.g. web network failure or unexpected database error), the unhandled exception halts the callback before `context.push` is reached. The tap is swallowed silently and nothing happens on screen.
- **How to Reproduce:**
  - **Platform:** Web, Android
  - **Steps:**
    1. Disconnect network on Web or trigger a failed Shabad/Bani query.
    2. Tap a search result tile or a Nitnem Bani card.
    3. The pre-load future throws an error, `context.push` is never called, and the UI remains unresponsive without showing an error screen.
- **Fix:** Wrap the pre-load `await` call in a `try/catch` block, or push the target screen directly and allow the destination screen to render its loading/error state.

#### 3. BaniDB 404 Date Archive Misleading Error Message
- **File:** `lib/features/hukamnama/presentation/hukamnama_screen.dart:128`
- **What Goes Wrong:** When querying a historical Hukamnama date that has no entry in the BaniDB archive (which returns an HTTP 404 response), `HukamnamaRepository.forDay` catches the 404 exception and returns `null`. `HukamnamaScreen` then displays a misleading error message asking the user to check their internet connection, even when the user is online.
- **How to Reproduce:**
  - **Platform:** Android, iOS, Web
  - **Steps:**
    1. Open the Hukamnama tab while connected to the internet.
    2. Select a date that returns a 404 from the BaniDB API.
    3. The screen shows "The Hukamnama of this day could not be loaded. Please check the internet connection." instead of indicating that no entry exists for that date.
- **Fix:** Distinguish 404 Not Found API responses from network errors in the repository and display an appropriate message for dates without a recorded Hukamnama.
