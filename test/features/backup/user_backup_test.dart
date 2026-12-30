import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/database/local_database.dart';
import 'package:gurbani_voice_search/core/database/schema/metadata_schema.dart';
import 'package:gurbani_voice_search/core/database/schema/tracker_schema.dart';
import 'package:gurbani_voice_search/features/backup/data/backup_file.dart';
import 'package:gurbani_voice_search/features/backup/data/user_backup.dart';

class _User extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;
  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}

/// In-memory user database with the app's schema; transactions are real (BEGIN /
/// ROLLBACK), so a failed import must leave everything as it was.
class _MemDb implements LocalDatabase {
  _MemDb(this.e);
  final QueryExecutor e;
  @override
  Future<T> read<T>(Future<T> Function(QueryExecutor executor) action) => action(e);
  @override
  Future<T> transaction<T>(Future<T> Function(QueryExecutor executor) action) async {
    await e.runCustom('BEGIN');
    try {
      final result = await action(e);
      await e.runCustom('COMMIT');
      return result;
    } catch (_) {
      await e.runCustom('ROLLBACK');
      rethrow;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<QueryExecutor> _newDb() async {
  final e = NativeDatabase.memory();
  await e.ensureOpen(_User());
  await e.runCustom('PRAGMA foreign_keys = ON');
  await MetadataSchema.create(e);
  await TrackerSchema.create(e);
  await MetadataSchema.ensureColumns(e);
  await TrackerSchema.ensureColumns(e);
  return e;
}

Future<void> _set(QueryExecutor e, String key, String value) =>
    e.runCustom('INSERT OR REPLACE INTO app_metadata VALUES (?, ?, ?)', [key, value, '2026-12-30T00:00:00Z']);

/// Some of everything the user can make.
Future<void> _fill(QueryExecutor e) async {
  await _set(e, 'tab_order', '["/","/nitnem","/tracker"]');
  await _set(e, 'bani_order', '[2,1,3]');
  await _set(e, 'display_settings_shabad', '{"fontSizeGurmukhi":30}');
  await _set(e, 'daily_reminders_enabled', 'true');
  await _set(e, 'daily_reminders_scheduled_on', '2026-12-30|true|Asia/Kolkata'); // device only
  await _set(e, 'nanakshahi_calendar_json', '{"big":"cache"}'); // device only
  await e.runCustom("INSERT INTO trackers VALUES ('t1', 'japji', 'Japji Sahib', 40, 1, '2026-12-01', NULL, 'Path', '2026-12-01')");
  await e.runCustom("INSERT INTO tracker_logs (tracker_id, log_date, count, input_mode, created_at) "
      "VALUES ('t1', '2026-12-02', 1, 'tap', '2026-12-02'), ('t1', '2026-12-03', 2, 'tap', '2026-12-03')");
  await e.runCustom("INSERT INTO prakarans (id, name, created_at) VALUES ('p1', 'My Kirtan', '2026-12-05')");
  await e.runCustom("INSERT INTO prakarans (id, name, created_at, preset_id, preset_name) "
      "VALUES ('c1', 'Prakash Purab', '2026-12-05', 'prakash_purab', 'Prakash Purab')");
  await e.runCustom("INSERT INTO prakaran_items (prakaran_id, shabad_id, verse_id, title_gurmukhi, created_at, sort_order) "
      "VALUES ('p1', '2897', '123', 'ਹਰਿ ਪਹਿਲੜੀ ਲਾਵ', '2026-12-05', 0), ('c1', '188', NULL, 'ਸਤਿਗੁਰ', '2026-12-05', NULL)");
  await e.runCustom("INSERT INTO search_history (shabad_id, query, gurmukhi, source_name, ang, viewed_at_utc) "
      "VALUES (2897, 'hpl', 'ਹਰਿ ਪਹਿਲੜੀ', 'SGGS', 773, '2026-12-06')");
}

Future<List<Map<String, Object?>>> _rows(QueryExecutor e, String table) =>
    e.runSelect('SELECT * FROM $table ORDER BY rowid', []);

void main() {
  test('export then import on another device: everything the user made comes back', () async {
    final phoneA = await _newDb();
    await _fill(phoneA);
    final text = await UserBackup.export(_MemDb(phoneA), now: DateTime.utc(2026, 12, 30, 8));

    final phoneB = await _newDb();
    await _set(phoneB, 'nanakshahi_calendar_json', '{"phone":"B"}');
    await _set(phoneB, 'calendar_reminders_scheduled_on', 'B-stamp');
    await _set(phoneB, 'tab_order', '["/about"]'); // B's own data: replaced
    await phoneB.runCustom("INSERT INTO trackers VALUES ('tB', 'x', 'Old', NULL, NULL, '2026-01-01', NULL, 'x', '2026-01-01')");

    final backup = UserBackup.parse(text);
    expect(backup.createdAt, DateTime.utc(2026, 12, 30, 8).toLocal());
    expect(backup.summary.trackers, 1);
    expect(backup.summary.prakarans, 1, reason: 'Collections folders are not counted');
    expect(backup.summary.prakaranShabads, 1);
    expect(backup.summary.history, 1);
    await UserBackup.import(_MemDb(phoneB), backup);

    for (final table in ['trackers', 'tracker_logs', 'prakarans', 'prakaran_items', 'search_history']) {
      expect(await _rows(phoneB, table), await _rows(phoneA, table), reason: table);
    }
    final settings = {for (final r in await _rows(phoneB, 'app_metadata')) r['key']: r['value']};
    expect(settings['tab_order'], '["/","/nitnem","/tracker"]');
    expect(settings['bani_order'], '[2,1,3]');
    expect(settings['daily_reminders_enabled'], 'true');
    expect(settings['nanakshahi_calendar_json'], '{"phone":"B"}', reason: 'this device\'s cache is kept');
    expect(settings.containsKey('daily_reminders_scheduled_on'), isFalse, reason: 'device stamp not exported');
    expect(settings.containsKey('calendar_reminders_scheduled_on'), isFalse, reason: 'reminders scheduled again');

    // New rows after the import keep working (AUTOINCREMENT continues after the restored ids).
    await phoneB.runCustom("INSERT INTO tracker_logs (tracker_id, log_date, count, input_mode, created_at) "
        "VALUES ('t1', '2026-12-31', 1, 'tap', '2026-12-31')");
    expect((await _rows(phoneB, 'tracker_logs')).last['id'], 3);
  });

  test('the backup leaves out this device\'s caches and stamps', () async {
    final e = await _newDb();
    await _fill(e);
    final json = jsonDecode(await UserBackup.export(_MemDb(e))) as Map<String, dynamic>;
    final keys = [for (final r in json['tables']['app_metadata'] as List) r['key']];
    expect(keys, isNot(contains('nanakshahi_calendar_json')));
    expect(keys, isNot(contains('daily_reminders_scheduled_on')));
    expect(json['format'], UserBackup.format);
  });

  test('not a backup / newer backup / damaged file: clear message, nothing changed', () async {
    expect(() => UserBackup.parse('hello'), throwsA(isA<BackupException>()));
    expect(() => UserBackup.parse('{"format":"other","tables":{}}'), throwsA(isA<BackupException>()));
    expect(
      () => UserBackup.parse('{"format":"gurbani_sagar_backup","version":99,"tables":{}}'),
      throwsA(predicate((e) => e.toString().contains('newer version'))),
    );
    expect(
      () => UserBackup.parse('{"format":"gurbani_sagar_backup","version":1,"tables":{"trackers":[1]}}'),
      throwsA(isA<BackupException>()),
    );

    // Reads fine but a row breaks a rule (no title): the whole import is rolled back.
    final e = await _newDb();
    await _fill(e);
    final before = await _rows(e, 'trackers');
    final broken = UserBackup.parse(jsonEncode({
      'format': UserBackup.format,
      'version': 1,
      'tables': {
        'trackers': [
          {'id': 'x', 'template_type': 'x', 'start_date': 'x', 'unit_name': 'x', 'created_at': 'x'},
        ],
      },
    }));
    await expectLater(UserBackup.import(_MemDb(e), broken), throwsA(isA<BackupException>()));
    expect(await _rows(e, 'trackers'), before);
  });

  test('columns the app does not know (newer backup) are skipped; older backups without a table keep it', () async {
    final e = await _newDb();
    await _fill(e);
    final history = await _rows(e, 'search_history');
    final backup = UserBackup.parse(jsonEncode({
      'format': UserBackup.format,
      'version': 1,
      'tables': {
        'trackers': [
          {
            'id': 'n1', 'template_type': 'x', 'title': 'New', 'start_date': '2026-12-30', 'unit_name': 'Path',
            'created_at': '2026-12-30', 'colour': 'blue', // unknown column
          },
        ],
      },
    }));
    await UserBackup.import(_MemDb(e), backup);
    expect([for (final r in await _rows(e, 'trackers')) r['id']], ['n1']);
    expect(await _rows(e, 'search_history'), history, reason: 'not in the backup: left as it was');
  });

  test('file name', () {
    expect(backupFileName(DateTime(2026, 1, 5)), 'GurbaniSagar-backup-2026-01-05.json');
  });
}
