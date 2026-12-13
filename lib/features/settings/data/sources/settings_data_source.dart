import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/local_database.dart';
import '../../../../core/database/user_data_migration.dart';
import '../../../../core/di/core_providers.dart';
import '../../domain/models/display_settings.dart';

class SettingsDataSource {
  final LocalDatabase _database;
  static const shabadKey = 'display_settings_shabad';
  static const baniKey = 'display_settings_bani';
  static const boldTextKey = 'is_bold_text_enabled';
  static const themeModeKey = 'app_theme_mode';
  static const sukhmaniAshtapadiKey = 'sukhmani_ashtapadi_index';
  static const voiceEngineKey = 'voice_engine';

  SettingsDataSource(this._database, this._ready);

  /// Completes once old settings were moved here (see UserDataMigration).
  final Future<void> _ready;

  Future<DisplaySettings> getDisplaySettings(String key) async {
    await _ready;
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT value FROM app_metadata WHERE key = ?',
          [key],
        ));

    if (rows.isEmpty) {
      return DisplaySettings.defaults();
    }

    final value = rows.first['value'] as String;
    try {
      return DisplaySettings.fromJson(jsonDecode(value));
    } catch (_) {
      return DisplaySettings.defaults();
    }
  }

  Future<void> saveDisplaySettings(String key, DisplaySettings settings) async {
    final value = jsonEncode(settings.toJson());
    final now = DateTime.now().toUtc().toIso8601String();

    await _ready;
    await _database.transaction((executor) async {
      await executor.runCustom(
        'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
        [key, value, now],
      );
    });
  }

  Future<bool> getBoldTextSettings() async {
    await _ready;
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT value FROM app_metadata WHERE key = ?',
          [boldTextKey],
        ));

    if (rows.isEmpty) {
      return false;
    }

    final value = rows.first['value'] as String;
    return value == 'true';
  }

  Future<void> saveBoldTextSettings(bool isBold) async {
    final now = DateTime.now().toUtc().toIso8601String();

    await _ready;
    await _database.transaction((executor) async {
      await executor.runCustom(
        'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
        [boldTextKey, isBold.toString(), now],
      );
    });
  }

  Future<ThemeMode> getThemeMode() async {
    await _ready;
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT value FROM app_metadata WHERE key = ?',
          [themeModeKey],
        ));

    if (rows.isEmpty) {
      return ThemeMode.light;
    }

    final value = rows.first['value'] as String;
    return value == 'dark' ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final value = mode == ThemeMode.dark ? 'dark' : 'light';

    await _ready;
    await _database.transaction((executor) async {
      await executor.runCustom(
        'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
        [themeModeKey, value, now],
      );
    });
  }

  /// Stored voice engine name ('whisper' / 'system'), or null if never chosen.
  Future<String?> getVoiceEngine() async {
    await _ready;
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT value FROM app_metadata WHERE key = ?',
          [voiceEngineKey],
        ));
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> saveVoiceEngine(String value) async {
    final now = DateTime.now().toUtc().toIso8601String();

    await _ready;
    await _database.transaction((executor) async {
      await executor.runCustom(
        'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
        [voiceEngineKey, value, now],
      );
    });
  }

  Future<int> getSukhmaniAshtapadiIndex() async {
    await _ready;
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT value FROM app_metadata WHERE key = ?',
          [sukhmaniAshtapadiKey],
        ));

    if (rows.isEmpty) {
      return 0;
    }

    final value = rows.first['value'] as String;
    return int.tryParse(value) ?? 0;
  }

  Future<void> saveSukhmaniAshtapadiIndex(int index) async {
    final now = DateTime.now().toUtc().toIso8601String();

    await _ready;
    await _database.transaction((executor) async {
      await executor.runCustom(
        'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
        [sukhmaniAshtapadiKey, index.toString(), now],
      );
    });
  }
}

/// Settings live in user_tracker.sqlite (with Tracker and Prakarans), not in
/// the downloadable Shabad database, so a database update never resets them.
final settingsDataSourceProvider = Provider<SettingsDataSource>((ref) {
  return SettingsDataSource(
    ref.watch(userTrackerDatabaseProvider),
    ref.watch(userDataReadyProvider.future),
  );
});
