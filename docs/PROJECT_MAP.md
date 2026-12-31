# Comprehensive Project Directory & File Map: Gurbani Sagar

This document maps every single feature, service, provider, screen, widget, schema, and build script in the **Gurbani Sagar** repository to its exact file location. Entry-level developers should use this map to locate files instantly.

---

## 1. App Shell, Router & Core Configuration
* **App Entry Point**: `lib/main.dart` (Initializes Flutter bindings & pre-fetches database paths)
* **Router & Navigation**: `lib/app/router/app_router.dart` (GoRouter setup for all screens)
* **App Shell Layout**: `lib/app/shell/app_shell.dart` (6 tabs: Search, Banis, Tracker, Calendar, Hukamnama, About; press and hold a tab and drag it to reorder; labels and icons keep their normal size on one line; when the tabs don't fit (6 on a phone) the bottom bar scrolls sideways, `_ScrollableBar`, with a fade + arrow at a side with hidden tabs and a one-time slide hint; flow: `docs/flows/app/tab_bar.md`)
* **Calendar tab** (SGPC Nanakshahi Jantri, both dates, month grids, Gurpurabs / historic days, reminders 3 days ahead): `lib/features/calendar/` (data typed from the Jantri in `tool/calendar/sammat_*.txt`, built by `bin/build_calendar.dart`, published with `tool/upload_db.sh 10`; built-in copy `data/calendar_builtin.g.dart`; flow: `docs/flows/calendar/nanakshahi_calendar.md`)
* **Tab order**: `lib/app/shell/tab_order.dart` (`tabOrderProvider`, key `tab_order`; new tabs in updates are added at the end; `tab_order_version` resets everyone to the default order once when `tabOrderVersion` is raised; slide hint shown once, key `tab_hint_shown`)
* **Hukamnama tab** (Sri Harmandir Sahib, BaniDB `/v2/hukamnamas/today` and `/{y}/{m}/{d}`, archive from 2002): `lib/features/hukamnama/` (`data/hukamnama_repository.dart`: last 30 days in its own small file `hukamnama.json` (date + Shabad IDs) in the app documents folder, web in memory; Shabads read from the offline Shabads DB via `shabadDetailsProvider`, never written; `presentation/hukamnama_screen.dart`; flow: `docs/flows/hukamnama/hukamnama.md`)
* **App Theme**: `lib/app/theme/app_theme.dart` (Material 3 Light/Dark themes & MuktaGurmukhi font config)
* **Large system text layout**: `lib/core/widgets/big_text_layout.dart` (`AdaptiveActionRow`, `AdaptiveSwitchListTile`, `WrapRow`: the button goes below a text that would get fewer than ~12 letters per line; text sizes never change; flow: `docs/flows/app/big_text_layout.md`)
* **App Constants**: `lib/core/constants/app_constants.dart` (Global constants, database download URLs)
* **Core Providers**: `lib/core/di/core_providers.dart` (Riverpod dependency injection setup)

---

## 2. Core Databases & Schemas
* **Database Driver**: `lib/core/database/local_database.dart` (Drift ORM & SQLite manager)
* **Contains search index**: `lib/core/database/contains_index.dart` (FTS5 trigram table `verses_fts`; built by `bin/add_search_index.dart`; see `docs/flows/shabad/search.md` "Speed")
* **Database Download Notifier**: `lib/core/database/database_download_notifier.dart` (Downloading offline databases; checked by size + SHA-256, pauses in the background and continues, damaged files removed on start; flow: `docs/flows/app/db_download.md`)
* **Metadata Schema**: `lib/core/database/schema/metadata_schema.dart` (`app_metadata` key-value table)
* **Production Schema**: `lib/core/database/schema/production_schema.dart` (`verses` table schema)
* **Tracker Schema**: `lib/core/database/schema/tracker_schema.dart` (`trackers`, `tracker_logs`, `prakarans`, `prakaran_items`, `search_history`)

---

## 3. Feature 1: Shabad Search Engine & Custom Keyboard

### **Presentation & UI**
* **Main Search Screen**: `lib/features/search/presentation/shabad_page.dart` & `lib/features/search/presentation/search_screen.dart`
* **In-App Custom Keyboard**: `lib/features/search/presentation/widgets/custom_keyboard.dart` (5-key x 7-row Punjabi Varg keyboard & English layout)
* **Search Field Widget**: `lib/features/search/presentation/widgets/search_field_widget.dart`
* **History Modal Widget**: `lib/features/search/presentation/widgets/search_history_modal.dart`
* **Nitnem Screen**: `lib/features/search/presentation/nitnem_screen.dart` (My order: `BanisNotifier.reorder` in `lib/features/search/domain/providers/bani_providers.dart`, test `test/features/bani/bani_reorder_test.dart`)

### **Data & Repositories**
* **Local Search Data Source**: `lib/features/search/data/local_search_data_source.dart`
* **Remote Search Data Source**: `lib/features/search/data/remote_search_data_source.dart` (BaniDB API fallback)
* **Website voice search**: `lib/features/search/data/web_voice_index.dart` (in-browser matcher), `web_voice_search.dart` (download, jsDelivr / raw GitHub), `web_speech_recognizer_web.dart` (own Web Speech code); file `web_data/voice_index_v1.txt.gz` built by `bin/build_web_voice_index.dart`; flow: `docs/flows/shabad/voice_search_web.md`
* **Apple Punjabi voice search (iOS/macOS 26+ app)**: `packages/apple_speech` (Swift plugin, Apple SpeechTranscriber pa-IN, on the device), `lib/features/search/domain/services/roman_to_gurmukhi.dart` (Apple writes romanized text), used in `voice_search_provider.dart`; test-build logs `lib/core/debug/diag_log.dart`; check `dart run bin/check_voice_index.dart --apple` (cases in `tool/apple_speech/live_cases.tsv`), Mac mic test `integration_test/apple_voice_test.dart`; flow: `docs/flows/shabad/voice_search_apple.md`
* **SQLite Punjabi Repository**: `lib/features/search/data/sqlite_punjabi_search_repository.dart`
* **Search Result Mapper**: `lib/features/search/data/search_result_mapper.dart`

### **Domain Services & Models**
* **Gurmukhi Processor**: `lib/features/search/domain/services/gurmukhi_processor.dart` (Character cleaning, Vowel bearer equivalence, Gurmukhi initials extraction)
* **Search Query Builder**: `lib/features/search/domain/services/search_query_builder.dart` (Operator & Bindi queries)
* **Search Response Processor**: `lib/features/search/domain/services/search_response_processor.dart` (Deduplication & rank sorting)
* **Search Models**: `lib/features/search/domain/models/` (`gurbani_search_result.dart`, `punjabi_search_query.dart`, `gurbani_corpus.dart`, `shabad_navigation.dart`)
* **Keyboard Providers**: `lib/features/search/providers/keyboard_providers.dart`
* **Search Providers**: `lib/features/search/domain/providers/search_providers.dart` & `shabad_providers.dart`

---

## 4. Feature 2: Shabad Reading, Bani Suite & SGGS 1430 Angs

### **Presentation & UI**
* **Shabad Reading Screen**: `lib/features/search/shabad/presentation/shabad_screen.dart`
* **Shabad Settings Dialog**: `lib/features/search/shabad/presentation/widgets/shabad_settings_dialog.dart`
* **Bani Reading Screen**: `lib/features/search/bani/presentation/bani_screen.dart` (one list per Bani, titled with its name; Sukhmani position memory)
* **Bani "Jump to" list**: `lib/features/search/bani/domain/bani_outline.dart` (sections + Pauris from the Nitnem DB; Asa di Vaar Chant 1–24) and `lib/features/search/bani/presentation/widgets/bani_jump_sheet.dart`
* **Bani Settings Dialog**: `lib/features/search/bani/presentation/widgets/bani_settings_dialog.dart` (Multi-Maryada selector)
* **Jaap Sahib Paragraph View**: `lib/features/search/bani/presentation/widgets/bani_paragraph_view.dart`
* **Whole SGGS 1430 Ang Reader**: `lib/features/search/shabad/presentation/sggs_ang_screen.dart` (swipe / arrows between Angs, `GoToAngDialog` 1-1430; last Ang in `sggsLastAngProvider`, key `sggs_last_ang`; web reads BaniDB `/angs/{ang}/G`)
* **English Bani names (Banis home only, "ਪੰ | EN")**: `lib/features/search/domain/bani_names_en.dart` (key `banis_names_english`)

### **Shared Display Components**
* **Verse View Widget**: `lib/features/search/shared/presentation/widgets/gurbani_verse_view.dart`
* **Gurbani Header Widget**: `lib/features/search/shared/presentation/widgets/gurbani_header.dart`
* **Pinch-To-Zoom Wrapper**: `lib/features/search/shared/presentation/widgets/pinch_to_zoom_wrapper.dart` (zooms all visible texts together, rule `DisplaySettings.zoomedFrom`; flow: `docs/flows/shabad/gurbani_visibility.md`)
* **Gurmukhi switch / visible Gurbani texts**: `DisplaySettings.showGurmukhi`, `VerseText.showsGurmukhi` / `copyText` (`lib/features/search/shared/domain/verse_text.dart`); at least one of Gurmukhi, Hindi, English transliteration stays on
* **Hindi Vishram check (analysis, not in the app)**: `bin/check_hindi_vishram.dart`
* **Vishrams from Shabad OS (database build)**: `bin/add_vishrams.dart` + `bin/src/shabados_vishrams.dart` (fills empty Vishrams of Sri Dasam Granth and Bhai Gurdas Ji's Vaaran; test `test/tool/shabados_vishrams_test.dart`; flow: `docs/flows/nitnem/reading.md` 3.1)
* **Vishram Pause Service**: `lib/features/search/domain/services/vishram_service.dart` (Orange for Long pauses, Green for Short pauses)

---

## 5. Feature 3: Nitnem Tracker & Spiritual Analytics

### **Presentation & UI**
* **Tracker Dashboard Screen**: `lib/features/tracker/presentation/tracker_list_screen.dart`
* **Tracker Details Screen**: `lib/features/tracker/presentation/tracker_details_page.dart` (empty while closing after a delete; test `test/features/tracker/tracker_details_deleted_test.dart`)
* **Tracker Creation Wizard**: `lib/features/tracker/presentation/tracker_creation_wizard.dart`
* **Progress Update Modal**: `lib/features/tracker/presentation/progress_update_modal.dart`

### **Data & Analytics Services**
* **Tracker Repository**: `lib/features/tracker/data/tracker_repository.dart`
* **Tracker Analytics Service**: `lib/features/tracker/domain/services/tracker_analytics_service.dart` (Calculates pace, daily averages, status badges)
* **Tracker View Model**: `lib/features/tracker/presentation/tracker_view_model.dart`
* **Tracker Models**: `lib/features/tracker/domain/models/tracker_models.dart`

---

## 6. Feature 4: Prakaran (Custom Shabad Folders)
* **Prakaran Repository**: `lib/features/prakaran/data/prakaran_repository.dart`
* **Prakaran Models**: `lib/features/prakaran/domain/models/prakaran_models.dart`
* **Folder List Screen**: `lib/features/prakaran/presentation/prakaran_list_screen.dart` (Folder rename/delete actions)
* **Folder Details Screen**: `lib/features/prakaran/presentation/prakaran_details_screen.dart` (Deep-linked verse scrolling & highlighting)
* **Add to Prakaran picker**: `lib/features/prakaran/presentation/widgets/add_to_prakaran_dialog.dart` (Collections folded)
* **Collections (predefined)**: `assets/prakarans/predefined_prakarans.json` (source of truth), checked by `bin/check_prakarans.dart`, published by `./tool/upload_db.sh 8`; flow: `docs/flows/shabad/prakaran.md`; v5 backup: `backups/collections/`

---

## 7. Feature 5: About Section, Settings & Theming
* **Backup & Restore**: `lib/features/backup/data/user_backup.dart` (export / import of `user_tracker.sqlite`'s tables as one JSON file), `backup_file.dart` (+ `_io` / `_web`: share menu, Save dialog, download; file picker `file_selector`), `lib/app/app_restart.dart` (app reloads after an import); Android's own backup: `android/app/src/main/res/xml/backup_rules.xml` + `data_extraction_rules.xml` (only `user_tracker.sqlite`), `NewInstallCheck` in `lib/core/database/user_data_migration.dart`; flow: `docs/flows/app/backup_restore.md`
* **About Page**: `lib/features/about/presentation/about_page.dart` ("Settings" card at the top and gear icon top right → Settings; Walkthrough accordion: 11 sections EN + PA, keys `_featureKeys` (10 Backup & Restore, 11 Tabs & Settings); Web/iOS guide (shows the real address `gurbani-voice-searcher.web.app`; the Home Screen app needs internet, voice search only in Safari), Feedback mailer, credits; app version at the bottom (`package_info_plus`))
* **Settings Page**: `lib/features/settings/presentation/settings_page.dart` (route `/about/settings`, `AppRoute.settings`, tab bar hidden like other detail screens): Appearance (Text Weight, Night Mode), Reminders (Daily Path), Voice Search (Offline Voice), Offline Data (Gurbani databases Download again, Remove Offline Data; phones only), Your Data (Backup & Restore); flow: `docs/flows/app/settings.md`
* **Foundation Page**: `lib/features/foundation/presentation/foundation_page.dart`
* **Display Settings Notifier**: `lib/features/settings/presentation/display_settings_notifier.dart` (also the app's Text Weight in About → Settings, for app text only: `TextBoldness` Normal / Bold; `boldWeight` w700 / w900, `strongBoldWeight` w800 / w900 for titles, `appWeight(x)` for text with its own weight (x in Normal, w900 in Bold); widgets watch `appTextWeightProvider` via `watchAppTextBold(ref)` and everything is redrawn once on a change). Gurbani on reading screens (Tukks, meanings, transliteration, Ang/Raag header, search results, saved Tukks): `DisplaySettings.gurbaniBold` (gear: "Gurbani Text Normal / Bold", w700 / w900), separate for Shabads and Banis
* **Fonts**: `assets/fonts/NotoSansGurmukhi-*.ttf` (Regular, Bold, ExtraBold, Black; OFL licence in `assets/fonts/`), family `NotoSansGurmukhi` in `lib/app/theme/app_theme.dart`. Web only: Latin fallback `RobotoLatin` (`assets/fonts/Roboto-*.ttf`, Regular/Bold/ExtraBold/Black, OFL `OFL-Roboto.txt`), because Flutter web downloads only Roboto Regular (Normal and Bold looked the same there); phones use the system font
* **Settings Data Source**: `lib/features/settings/data/sources/settings_data_source.dart` (SQLite metadata manager)
* **Display Settings Model**: `lib/features/settings/domain/models/display_settings.dart`

---

* **App icon**: `assets/icons/icon.png` (512) is the source. Android/iOS via `flutter_launcher_icons` (pubspec). Web/PWA: `web/favicon.png`, `web/icons/Icon-192/512.png` (same picture), `web/icons/Icon-maskable-*.png` + `web/icons/apple-touch-icon.png` (inner part without the white corners); colours in `web/manifest.json` / `web/index.html` (`#1F3A5F`). Made with `sips` (resize / centre crop 420)

## 8. Build & Release Automation Scripts
* **Bash Build Menu**: `menu.sh` (Linux / macOS interactive build script; option 3 = website: build, SEO pages, deploy)
* **Website pages for search engines (SEO)**: `bin/build_seo_pages.dart` + `bin/src/seo_pages.dart` (after `flutter build web`: `/banis/` (the app's Banis tab groups) and one page per Bani from the Nitnem DB in the app's look, `robots.txt`, `sitemap.xml`; test `test/tool/seo_pages_test.dart`, also checks the groups match `BaniGroups.all`); title, description, preview tags and loading intro in `web/index.html`; flow: `docs/flows/app/seo_pages.md`
* **PowerShell Build Menu**: `menu.ps1` (Windows interactive build script)
* **Bani Sync Script**: `bin/sync_banis.dart`
* **Shabad Sync Script**: `bin/sync_shabads.dart`
* **Contains index build step**: `bin/add_search_index.dart` (run by `tool/upload_db.sh` builds; checks index = plain search)
* **Offline voice download + About switch logic**: `lib/features/search/presentation/providers/voice_model_download_provider.dart` (`voiceSwitchAction`)
* **Reminders first-start question**: `lib/features/reminders/presentation/reminders_prompt_dialog.dart`
* **Build / upload menu**: `tool/upload_db.sh` (databases, voice model, Collections: `./tool/upload_db.sh 8`)
* **Collections check**: `bin/check_prakarans.dart`; optional Mac-app import: `bin/export_prakarans.dart`
* **Collections from Kirtan PDFs** (Gurbani only, exact matches): `tool/pdf_collections/extract.swift` → `bin/pdf_collections.dart` (review lists in `temp/review/`) → `bin/pdf_collections_apply.dart` (configs `tool/pdf_collections/*.json`, topic groups `tool/pdf_collections/topic_groups.json`)
* **Collections loading message**: `lib/features/prakaran/presentation/widgets/prakaran_loading.dart`
* **Scroll performance test (device)**: `integration_test/scroll_perf_test.dart` + `test_driver/perf_driver.dart` (run with `--keep-app-running`)
