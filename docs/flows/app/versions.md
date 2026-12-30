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

**Not done on purpose:** Flutter 3.47 marks `package:flutter/material.dart` as deprecated in favour of the
separate `material_ui` package (53 "info" notes in `flutter analyze`, one per file). `material_ui` is a
separate copy of the Material widgets; our packages still use the old import, and mixing both copies can
break themes and dialogs. The old import still works. Move over when the packages we use have moved.

`flutter pub upgrade` also added an `analyzer: exclude:` block (build and platform folders) to
`analysis_options.yaml`.

Checked: 99 tests; debug + release APK and web build; emulator (debug, Android 16): search, Shabad at
the searched Tukk, Banis / Japji Sahib, Calendar dates, Calendar reminders scheduled (19) and switched off,
font scale 2.0; web (release, narrow + wide).
