import 'dart:convert';

import 'package:drift/drift.dart';

import '../../settings/data/sources/settings_data_source.dart';
import '../../../core/database/local_database.dart';

/// Backup file of the user's own data (About → Backup & Restore).
///
/// Everything the user makes or chooses lives in user_tracker.sqlite: settings
/// (`app_metadata`: tab order, Bani order, display settings, reminders…), search
/// history, Trackers with their logs, and Prakarans (own folders, saved Tukks and the
/// Collections with the user's changes). The backup is these tables as JSON, so it
/// works on every platform and survives later schema changes (unknown columns are
/// skipped, missing ones stay empty).
///
/// Import **replaces** the user's data with the backup's, in one transaction: a file
/// that cannot be read changes nothing. Flow doc: docs/flows/app/backup_restore.md.
class UserBackup {
  static const format = 'gurbani_sagar_backup';
  static const version = 1;

  /// Parents before children (foreign keys).
  static const tables = ['app_metadata', 'search_history', 'trackers', 'tracker_logs', 'prakarans', 'prakaran_items'];

  /// Settings that belong to this device, not to the user: never exported or imported.
  static const deviceKeys = {
    SettingsDataSource.calendarCacheKey,
    SettingsDataSource.remindersScheduledOnKey,
    SettingsDataSource.calendarRemindersScheduledOnKey,
  };

  /// Kept on import (a cache). The "scheduled on" stamps are removed, so the reminders
  /// are scheduled again from the restored choices (the caller cancels the old ones).
  static const keptOnImport = [SettingsDataSource.calendarCacheKey];

  /// The backup file's text (pretty JSON).
  static Future<String> export(LocalDatabase db, {DateTime? now}) async {
    final data = <String, List<Map<String, Object?>>>{};
    await db.read((e) async {
      for (final table in tables) {
        var rows = await e.runSelect('SELECT * FROM $table', []);
        if (table == 'app_metadata') rows = [for (final r in rows) if (!deviceKeys.contains(r['key'])) r];
        data[table] = rows;
      }
    });
    return const JsonEncoder.withIndent(' ').convert({
      'format': format,
      'version': version,
      'app': 'Gurbani Sagar',
      'created_at': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'summary': summaryOf(data).toJson(),
      'tables': data,
    });
  }

  /// Reads a backup file without changing anything. Throws [BackupException].
  static BackupFile parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } catch (_) {
      throw const BackupException('This file is not a Gurbani Sagar backup.');
    }
    if (json is! Map || json['format'] != format || json['tables'] is! Map) {
      throw const BackupException('This file is not a Gurbani Sagar backup.');
    }
    if ((json['version'] as num? ?? 0) > version) {
      throw const BackupException('This backup was made by a newer version of the app. Please update the app first.');
    }
    final data = <String, List<Map<String, Object?>>>{};
    final raw = json['tables'] as Map;
    for (final table in tables) {
      final rows = raw[table];
      if (rows == null) continue;
      if (rows is! List || rows.any((r) => r is! Map)) {
        throw const BackupException('This backup file is damaged.');
      }
      data[table] = [for (final r in rows) Map<String, Object?>.from(r as Map)];
    }
    return BackupFile(createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal(), tables: data);
  }

  /// Replaces the user's data with [backup] (all or nothing).
  static Future<void> import(LocalDatabase db, BackupFile backup) async {
    try {
      await db.transaction((e) async {
        // Children first, then the parents (the backup's tables only).
        for (final table in tables.reversed) {
          if (!backup.tables.containsKey(table)) continue;
          if (table == 'app_metadata') {
            await e.runCustom(
              'DELETE FROM app_metadata WHERE key NOT IN (${List.filled(keptOnImport.length, '?').join(', ')})',
              keptOnImport,
            );
          } else {
            await e.runCustom('DELETE FROM $table');
          }
        }
        for (final table in tables) {
          final rows = backup.tables[table];
          if (rows == null || rows.isEmpty) continue;
          final columns = {
            for (final c in await e.runSelect('PRAGMA table_info($table)', [])) c['name'] as String,
          };
          // Rows grouped by their columns: one statement per shape, run as a batch.
          final statements = <String>[];
          final arguments = <ArgumentsForBatchedStatement>[];
          for (final row in rows) {
            if (table == 'app_metadata' && deviceKeys.contains(row['key'])) continue;
            final names = [for (final k in row.keys) if (columns.contains(k)) k];
            if (names.isEmpty) continue;
            final sql = 'INSERT INTO $table (${names.join(', ')}) VALUES (${List.filled(names.length, '?').join(', ')})';
            var index = statements.indexOf(sql);
            if (index < 0) {
              statements.add(sql);
              index = statements.length - 1;
            }
            arguments.add(ArgumentsForBatchedStatement(index, [for (final k in names) row[k]]));
          }
          if (arguments.isNotEmpty) await e.runBatched(BatchedStatements(statements, arguments));
        }
      });
    } on BackupException {
      rethrow;
    } catch (e) {
      throw BackupException('This backup could not be restored. Nothing was changed. ($e)');
    }
  }

  static BackupSummary summaryOf(Map<String, List<Map<String, Object?>>> data) {
    final folders = data['prakarans'] ?? const [];
    final ownFolderIds = {for (final f in folders) if (f['preset_id'] == null) f['id']};
    return BackupSummary(
      trackers: data['trackers']?.length ?? 0,
      prakarans: ownFolderIds.length,
      prakaranShabads: (data['prakaran_items'] ?? const []).where((i) => ownFolderIds.contains(i['prakaran_id'])).length,
      history: data['search_history']?.length ?? 0,
      settings: data['app_metadata']?.length ?? 0,
    );
  }
}

/// A parsed backup file.
class BackupFile {
  const BackupFile({required this.createdAt, required this.tables});

  final DateTime? createdAt;
  final Map<String, List<Map<String, Object?>>> tables;

  BackupSummary get summary => UserBackup.summaryOf(tables);
}

/// What a backup holds, for the dialogs ("3 Trackers, 5 Prakarans…").
class BackupSummary {
  const BackupSummary({
    required this.trackers,
    required this.prakarans,
    required this.prakaranShabads,
    required this.history,
    required this.settings,
  });

  final int trackers;
  final int prakarans; // the user's own folders (Collections not counted)
  final int prakaranShabads; // Shabads in the user's own folders
  final int history;
  final int settings;

  Map<String, int> toJson() => {
        'trackers': trackers,
        'prakarans': prakarans,
        'prakaran_shabads': prakaranShabads,
        'history': history,
        'settings': settings,
      };

  /// One line per kind, e.g. "2 Trackers".
  List<String> get lines => [
        _count(trackers, 'Tracker'),
        '${_count(prakarans, 'Prakaran')} (${_count(prakaranShabads, 'Shabad')})',
        _count(history, 'history entry', 'history entries'),
        'Settings (tab order, Bani order, text sizes, reminders…)',
      ];

  static String _count(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';
}

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}
