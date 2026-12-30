import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import '../di/core_providers.dart';
import 'local_database.dart';

/// One-time move of the user's own data out of the downloadable Shabad
/// database into user_tracker.sqlite (which already holds Tracker and
/// Prakarans), so downloading a new database never erases it.
///
/// Copies `app_metadata` (all settings) and `search_history`. Existing rows in
/// user_tracker.sqlite win (INSERT OR IGNORE). The old rows are left untouched
/// in the Shabad database. Runs once, remembered by [_doneKey].
class UserDataMigration {
  static const _doneKey = 'user_data_moved_v1';

  static Future<void> run({required LocalDatabase shabadDb, required LocalDatabase userDb}) async {
    try {
      final done = await userDb.read(
        (e) => e.runSelect('SELECT 1 FROM app_metadata WHERE key = ?', [_doneKey]),
      );
      if (done.isNotEmpty) return;

      // Fresh install (no Shabad database yet): nothing to move. Checking first
      // also avoids creating an empty Shabad database file by opening it.
      if (await shabadDb.databaseFileExists()) {
        // A freshly downloaded database has neither table: nothing to move.
        Future<List<Map<String, Object?>>> rowsOf(String table) =>
            shabadDb.read((e) => e.runSelect('SELECT * FROM $table', [])).catchError((_) => <Map<String, Object?>>[]);
        final settings = await rowsOf('app_metadata');
        final history = await rowsOf('search_history');
        await userDb.transaction((e) async {
          for (final r in settings) {
            await e.runCustom(
              'INSERT OR IGNORE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
              [r['key'], r['value'], r['updated_at_utc']],
            );
          }
          for (final r in history) {
            await e.runCustom(
              'INSERT OR IGNORE INTO search_history (shabad_id, query, gurmukhi, source_name, raag_name, '
              'writer_name, ang, viewed_at_utc, verse_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
              [
                r['shabad_id'],
                r['query'],
                r['gurmukhi'],
                r['source_name'],
                r['raag_name'],
                r['writer_name'],
                r['ang'],
                r['viewed_at_utc'],
                r['verse_id'],
              ],
            );
          }
        });
        debugPrint('${AppConstants.logTag} USER_DATA: moved ${settings.length} settings and '
            '${history.length} history rows to ${AppConstants.userTrackerDbFile}');
      }

      await userDb.transaction((e) => e.runCustom(
            'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
            [_doneKey, 'true', DateTime.now().toUtc().toIso8601String()],
          ));
    } catch (e) {
      // Never block the app: worst case the user sees default settings.
      debugPrint('${AppConstants.logTag} USER_DATA: move failed: $e');
    }
  }
}

/// Android's own backup (Google Drive) restores user_tracker.sqlite when the app is
/// installed again or on a new phone, but not the reminders scheduled on the old phone.
/// A small marker file (not backed up) tells a new install apart: there, the "scheduled
/// on" stamps are removed so the reminders are scheduled again. Rules:
/// android/app/src/main/res/xml/backup_rules.xml, docs/flows/app/backup_restore.md.
class NewInstallCheck {
  static const _marker = '.install_marker';

  /// Same keys as SettingsDataSource.remindersScheduledOnKey / calendarRemindersScheduledOnKey.
  static const stampKeys = ['daily_reminders_scheduled_on', 'calendar_reminders_scheduled_on'];

  static Future<void> run(LocalDatabase userDb) async {
    if (kIsWeb) return; // the browser's storage is not backed up
    try {
      final marker = File(p.join((await getApplicationDocumentsDirectory()).path, _marker));
      if (await marker.exists()) return;
      await userDb.transaction((e) => e.runCustom(
            'DELETE FROM app_metadata WHERE key IN (${List.filled(stampKeys.length, '?').join(', ')})',
            stampKeys,
          ));
      await marker.writeAsString(DateTime.now().toUtc().toIso8601String());
    } catch (e) {
      debugPrint('${AppConstants.logTag} USER_DATA: new-install check failed: $e');
    }
  }
}

/// Completes once the one-time move has run. Settings and search history wait
/// for it, so an updated app never shows defaults instead of the user's choices.
final userDataReadyProvider = FutureProvider<void>((ref) async {
  final userDb = ref.watch(userTrackerDatabaseProvider);
  await UserDataMigration.run(shabadDb: ref.watch(shabadDatabaseProvider), userDb: userDb);
  await NewInstallCheck.run(userDb);
});
