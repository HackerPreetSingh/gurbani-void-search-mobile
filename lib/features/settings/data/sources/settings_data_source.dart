import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/local_database.dart';
import '../../../../core/database/user_data_migration.dart';
import '../../../../core/di/core_providers.dart';
import '../../domain/models/display_settings.dart';

/// Settings are key/value rows in the `app_metadata` table.
class SettingsDataSource {
  final LocalDatabase _database;
  static const shabadKey = 'display_settings_shabad';
  static const baniKey = 'display_settings_bani';
  static const boldTextKey = 'is_bold_text_enabled';
  static const themeModeKey = 'app_theme_mode';
  static const sukhmaniAshtapadiKey = 'sukhmani_ashtapadi_index';
  static const voiceEngineKey = 'voice_engine';
  static const baniOrderKey = 'bani_order';
  static const banisViewKey = 'banis_view';
  static const sggsLastAngKey = 'sggs_last_ang';
  static const banisNamesEnglishKey = 'banis_names_english';
  static const tabOrderKey = 'tab_order';
  static const tabOrderVersionKey = 'tab_order_version';
  static const tabHintShownKey = 'tab_hint_shown';
  static const dailyRemindersKey = 'daily_reminders_enabled';
  static const remindersScheduledOnKey = 'daily_reminders_scheduled_on';
  static const calendarCacheKey = 'nanakshahi_calendar_json';
  static const calendarRemindersKey = 'calendar_reminders';
  static const calendarRemindersScheduledOnKey = 'calendar_reminders_scheduled_on';

  SettingsDataSource(this._database, this._ready);

  /// Completes once old settings were moved here (see UserDataMigration).
  final Future<void> _ready;

  /// The stored value for [key], or null if it was never saved.
  Future<String?> _get(String key) async {
    await _ready;
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT value FROM app_metadata WHERE key = ?',
          [key],
        ));
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> _set(String key, String value) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _ready;
    await _database.transaction((executor) => executor.runCustom(
          'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
          [key, value, now],
        ));
  }

  Future<DisplaySettings> getDisplaySettings(String key) async {
    final value = await _get(key);
    if (value == null) return DisplaySettings.defaults();
    try {
      return DisplaySettings.fromJson(jsonDecode(value));
    } catch (_) {
      return DisplaySettings.defaults();
    }
  }

  Future<void> saveDisplaySettings(String key, DisplaySettings settings) =>
      _set(key, jsonEncode(settings.toJson()));

  /// Text weight: 0 = Normal, 1 = Bold. Stored in the old bold switch's key. Normal looks like the
  /// former "Bold" ('true'), Bold like the former "Extra bold" ('extra'), so old choices map
  /// naturally (former Normal / Bold -> Normal, Extra bold -> Bold) and older app versions
  /// still show the same look.
  Future<int> getBoldLevel() async => await _get(boldTextKey) == 'extra' ? 1 : 0;

  Future<void> saveBoldLevel(int level) => _set(boldTextKey, level == 1 ? 'extra' : 'true');

  Future<ThemeMode> getThemeMode() async =>
      await _get(themeModeKey) == 'dark' ? ThemeMode.dark : ThemeMode.light;

  Future<void> saveThemeMode(ThemeMode mode) => _set(themeModeKey, mode == ThemeMode.dark ? 'dark' : 'light');

  /// Stored voice engine name ('whisper' / 'system'), or null if never chosen.
  Future<String?> getVoiceEngine() => _get(voiceEngineKey);

  Future<void> saveVoiceEngine(String value) => _set(voiceEngineKey, value);

  Future<int> getSukhmaniAshtapadiIndex() async => int.tryParse(await _get(sukhmaniAshtapadiKey) ?? '') ?? 0;

  Future<void> saveSukhmaniAshtapadiIndex(int index) => _set(sukhmaniAshtapadiKey, index.toString());

  /// Nitnem list order chosen by dragging (Bani ids), or null if never changed.
  Future<List<int>?> getBaniOrder() async {
    final value = await _get(baniOrderKey);
    if (value == null) return null;
    try {
      return [for (final id in jsonDecode(value) as List) (id as num).toInt()];
    } catch (_) {
      return null;
    }
  }

  Future<void> saveBaniOrder(List<int> ids) => _set(baniOrderKey, jsonEncode(ids));

  /// Banis tab layout ('list', 'boxes' or 'order'), or null if never chosen.
  Future<String?> getBanisView() => _get(banisViewKey);

  Future<void> saveBanisView(String value) => _set(banisViewKey, value);

  /// Last Ang read in Sri Guru Granth Sahib Ji (1-1430), or null if never opened.
  Future<int?> getSggsLastAng() async => int.tryParse(await _get(sggsLastAngKey) ?? '');

  Future<void> saveSggsLastAng(int ang) => _set(sggsLastAngKey, ang.toString());

  /// Banis home page: Bani names in English (true) or Gurmukhi (false, default).
  Future<bool> getBanisNamesEnglish() async => await _get(banisNamesEnglishKey) == 'true';

  Future<void> saveBanisNamesEnglish(bool english) => _set(banisNamesEnglishKey, english.toString());

  /// Order of the main tabs (their paths, e.g. ['/', '/nitnem', ...]), or null if never changed.
  Future<List<String>?> getTabOrder() async {
    final value = await _get(tabOrderKey);
    if (value == null) return null;
    try {
      return [for (final p in jsonDecode(value) as List) p as String];
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTabOrder(List<String> paths) => _set(tabOrderKey, jsonEncode(paths));

  /// Which default tab order the saved order is based on (0 if never saved).
  Future<int> getTabOrderVersion() async => int.tryParse(await _get(tabOrderVersionKey) ?? '') ?? 0;

  Future<void> saveTabOrderVersion(int version) => _set(tabOrderVersionKey, version.toString());

  /// True once the bottom bar has shown its "swipe for more tabs" hint.
  Future<bool> getTabHintShown() async => await _get(tabHintShownKey) == 'true';

  Future<void> saveTabHintShown() => _set(tabHintShownKey, 'true');

  /// Daily Path reminders (About page): true/false once decided, null before
  /// (they are on by default; the app asks for permission at first start).
  Future<bool?> getDailyRemindersChoice() async => switch (await _get(dailyRemindersKey)) {
        'true' => true,
        'false' => false,
        _ => null,
      };

  Future<void> saveDailyRemindersEnabled(bool on) => _set(dailyRemindersKey, on.toString());

  /// When and how the reminders were last scheduled ('2026-12-19|true|Asia/Kolkata'), or null.
  Future<String?> getRemindersScheduledOn() => _get(remindersScheduledOnKey);

  Future<void> saveRemindersScheduledOn(String date) => _set(remindersScheduledOnKey, date);

  /// The last downloaded Nanakshahi calendar (JSON), or null.
  Future<String?> getCalendarCache() => _get(calendarCacheKey);

  Future<void> saveCalendarCache(String json) => _set(calendarCacheKey, json);

  /// Calendar reminders ('off', 'gurpurabs', 'all'), or null if never chosen (= off).
  Future<String?> getCalendarReminders() => _get(calendarRemindersKey);

  Future<void> saveCalendarReminders(String mode) => _set(calendarRemindersKey, mode);

  /// What the calendar reminders were last scheduled with, or null.
  Future<String?> getCalendarRemindersScheduledOn() => _get(calendarRemindersScheduledOnKey);

  Future<void> saveCalendarRemindersScheduledOn(String stamp) => _set(calendarRemindersScheduledOnKey, stamp);
}

/// Settings live in user_tracker.sqlite (with Tracker and Prakarans), not in
/// the downloadable Shabad database, so a database update never resets them.
final settingsDataSourceProvider = Provider<SettingsDataSource>((ref) {
  return SettingsDataSource(
    ref.watch(userTrackerDatabaseProvider),
    ref.watch(userDataReadyProvider.future),
  );
});
