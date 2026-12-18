// Writes assets/prakarans/predefined_prakarans.json from the Collections tab of the
// Mac app (its user_tracker.sqlite): every folder, sub-folder and Shabad there,
// in the app's order, with the next version number. Optional path: used by
// tool/upload_db.sh option 9 ("Import Collections from the Mac app"), which then runs
// bin/check_prakarans.dart and uploads. Normally the JSON is edited directly (option 8).
//
//   dart run bin/export_prakarans.dart [path/to/user_tracker.sqlite]
//
// Exit codes: 0 = written, 3 = nothing changed, 1 = error or cancelled.
// How phones apply it: PrakaranRepository.syncPresets.
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// The app's order (dragged first); see PrakaranRepository.
const _order = 'COALESCE(sort_order, 1000000000), created_at';
const _jsonPath = 'assets/prakarans/predefined_prakarans.json';
const _shabadsDb = 'assets/database/shabads_offline.sqlite';
final _macDb =
    '${Platform.environment['HOME']}/Library/Containers/com.example.gurbaniVoiceSearch/Data/Documents/user_tracker.sqlite';

Never _fail(String msg) {
  stderr.writeln('\n✗ $msg');
  exit(1);
}

void main(List<String> args) {
  final dbPath = args.isNotEmpty ? args.first : _macDb;
  if (!File(dbPath).existsSync()) _fail('Not found: $dbPath\nRun the Mac app once (open it from Finder).');
  for (final side in ['-wal', '-journal']) {
    if (File('$dbPath$side').existsSync()) _fail('The Mac app is open (or has unsaved changes). Quit it, then try again.');
  }

  final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
  final columns = db.select('PRAGMA table_info(prakarans)').map((r) => r['name']).toSet();
  if (!columns.contains('preset_id')) _fail('This app database is from an older version. Open the new Mac app once.');

  var shabadCount = 0;
  Map<String, dynamic> folder(Row r) {
    final id = r['id'] as String;
    final shabads = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final i in db.select(
        'SELECT shabad_id, verse_id, title_gurmukhi FROM prakaran_items WHERE prakaran_id = ? ORDER BY $_order, id', [id])) {
      final shabadId = '${i['shabad_id']}';
      if (!seen.add(shabadId)) continue; // the same Shabad twice in one folder
      shabads.add({
        'shabad_id': shabadId,
        if (i['verse_id'] != null) 'verse_id': '${i['verse_id']}',
        'title': (i['title_gurmukhi'] as String).trim(),
      });
    }
    shabadCount += shabads.length;
    final children = db.select('SELECT * FROM prakarans WHERE parent_id = ? ORDER BY $_order', [id]).map(folder).toList();
    return {
      'id': r['preset_id'] ?? id,
      'name': (r['name'] as String).trim(),
      if (children.isNotEmpty) 'folders': children,
      if (shabads.isNotEmpty) 'shabads': shabads,
    };
  }

  final folders = db
      .select('SELECT * FROM prakarans WHERE parent_id IS NULL AND preset_id IS NOT NULL ORDER BY $_order')
      .map(folder)
      .toList();
  db.close();
  if (folders.isEmpty) _fail('The Collections tab is empty in $dbPath. Nothing to publish.');

  // Every Shabad must exist in the Shabads database the app downloads.
  if (File(_shabadsDb).existsSync()) {
    final shabads = sqlite3.open(_shabadsDb, mode: OpenMode.readOnly);
    final missing = <String>[];
    void check(Map<String, dynamic> f) {
      for (final s in (f['shabads'] as List? ?? const [])) {
        if (shabads.select('SELECT 1 FROM verses WHERE shabad_id = ? LIMIT 1', [int.parse(s['shabad_id'])]).isEmpty) {
          missing.add('${f['name']}: ${s['title']} (${s['shabad_id']})');
        }
      }
      (f['folders'] as List? ?? const []).cast<Map<String, dynamic>>().forEach(check);
    }

    folders.forEach(check);
    shabads.close();
    if (missing.isNotEmpty) _fail('Not in $_shabadsDb:\n  ${missing.join('\n  ')}');
  }

  // Compare with the current file.
  final file = File(_jsonPath);
  final old = file.existsSync() ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic> : <String, dynamic>{};
  final oldVersion = (old['version'] as num?)?.toInt() ?? 0;
  if (jsonEncode(old['folders']) == jsonEncode(folders)) {
    stdout.writeln('\nNo changes since version $oldVersion ($_jsonPath).');
    exit(3);
  }

  Map<String, String> flat(List? list, [String path = '']) {
    final out = <String, String>{};
    for (final f in (list ?? const []).cast<Map<String, dynamic>>()) {
      final p = '$path${f['name']}';
      out['folder ${f['id']}'] = '📁 $p';
      for (final s in (f['shabads'] as List? ?? const [])) {
        out['${f['id']}/${s['shabad_id']}'] = '$p: ${s['title']}';
      }
      out.addAll(flat(f['folders'] as List?, '$p / '));
    }
    return out;
  }

  final before = flat(old['folders'] as List?);
  final after = flat(folders);
  final added = after.keys.where((k) => !before.containsKey(k)).map((k) => after[k]);
  final removed = before.keys.where((k) => !after.containsKey(k)).map((k) => before[k]);
  final renamed = after.keys.where((k) => k.startsWith('folder ') && before.containsKey(k) && before[k] != after[k]);

  final version = oldVersion + 1;
  stdout.writeln('\nPredefined Prakarans from the Mac app: ${folders.length} collections, $shabadCount Shabads.');
  for (final a in added) {
    stdout.writeln('  + $a');
  }
  for (final r in removed) {
    stdout.writeln('  - $r');
  }
  for (final k in renamed) {
    stdout.writeln('  ~ ${before[k]}  →  ${after[k]}');
  }
  stdout.write('\nWrite this as version $version? (y/N) ');
  if (!(stdin.readLineSync() ?? '').trim().toLowerCase().startsWith('y')) {
    stdout.writeln('Cancelled. Nothing was written.');
    exit(1);
  }
  file
    ..createSync(recursive: true)
    ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert({
      'version': version,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      'folders': folders,
    })}\n');
  stdout.writeln('✓ Wrote $_jsonPath (version $version).');
}
