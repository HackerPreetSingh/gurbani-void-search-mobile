# Tool and package versions (updated 2026-12-30, branch `chore/upgrade-deps`)

| What | Before | Now | Why this one |
|---|---|---|---|
| Flutter | 3.44.8 (Dart 3.12.2) | **3.50.4** (Dart 3.14.4) | latest stable (`flutter upgrade`; the SDK's own modified `pubspec.lock` was kept with `git stash` in `~/flutter`) |
| Android Gradle Plugin | 9.0.1 | **9.3.1** | Flutter 3.50's own template version. 9.4.x needs Gradle 9.6, newer than Flutter 3.50 supports (max Gradle 9.5.0); 9.5.x is newer than Flutter knows |
| Gradle | 9.1.0 | **9.5.0** | Flutter 3.50's template / max supported |
| Kotlin | 2.3.20 | **2.4.20** | Flutter 3.50's template / max supported |
| compileSdk | 36 | **37** (Android 17) | flutter_local_notifications 23 needs it. Only which APIs the code may use |
| targetSdk | 36 | 36 | unchanged (runtime behaviour; Play requires 36 now) |
| minSdk | 24 (Android 7.0) | 24 | unchanged: nearly all phones |
| NDK | 29.0.13113456 | same | whisper_ggml (offline voice) needs NDK 29 |

Packages: `flutter pub upgrade --major-versions`: every direct package is on its latest version. Majors:
go_router 17 -> 18, flutter_local_notifications 22 -> 23, intl 0.19 -> 0.20, flutter_launcher_icons
0.13 -> 0.14 (dev). No code changes were needed (analyze: no errors or warnings).

**Moved to `material_ui` (2026-12-30, `chore/material-ui`):** Flutter 3.47 marks `package:flutter/material.dart`
as deprecated in favour of the separate `material_ui` package (53 "info" notes in `flutter analyze`). All 53 files
now import `package:material_ui/material_ui.dart` (`material_ui: ^1.14.0` in `pubspec.yaml`); analyze: no issues.
- `material_ui` is a **separate copy** of the Material classes (its own `ThemeData`, `MaterialApp`...), not the
  same ones. `go_router` 18 and `flutter_riverpod` 3.5 already use it. Before the move, `go_router` looked for
  `material_ui`'s `MaterialApp`, did not find ours (old copy) and used plain `WidgetsApp` pages, so screen
  changes lost the Android (predictive back) transition. After the move it finds it again: same transitions as
  before the upgrade (both copies default to `PredictiveBackPageTransitionsBuilder` on Android).
- Still on the old import, checked harmless: `speech_to_text` (`speech_to_text_provider.dart`) and
  `super_sliver_list` (`render_object.dart`) use no Theme or Material widgets.
- **Same look as before:** `material_ui` 1.12 changed the dim behind dialogs, bottom sheets and the drawer from
  black 54% to the scrim colour at 32%. `app_theme.dart` sets `barrierColor` / `modalBarrierColor` / `scrimColor`
  to `Colors.black54`, as before. Other changes up to 1.14 are opt-in (Material 3 Expressive variants,
  `Typography.material2025`, `LoadingIndicator`) or do not affect our screens (TabBar indicator at least 24 dp,
  dialog with only actions). Checked by comparing screenshots of 14 screens before and after (emulator).
- No `flutter_localizations` in the app (English only), so no localization delegates to move.

`flutter pub upgrade` also added an `analyzer: exclude:` block (build and platform folders) to
`analysis_options.yaml`.

Checked: 99 tests; debug + release APK and web build; emulator (debug, Android 16): search, Shabad at
the searched Tukk, Banis / Japji Sahib, Calendar dates, Calendar reminders scheduled (19) and switched off,
font scale 2.0; web (release, narrow + wide).
