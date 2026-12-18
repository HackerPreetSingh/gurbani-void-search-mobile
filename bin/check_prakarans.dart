// Checks assets/prakarans/predefined_prakarans.json (the Collections, the single
// source of truth) and makes it ready to publish. Used by tool/upload_db.sh option 8,
// which then uploads it:
//
//   dart run bin/check_prakarans.dart
//
// * Every folder needs a unique `id` and a `name`; ids are what phones remember, so
//   don't change an id unless the folder should be treated as new.
// * A Shabad entry needs `verse_id` (the line to open at; = verses.id) or `shabad_id`.
//   Missing `shabad_id` / `title` are filled in from assets/database/shabads_offline.sqlite,
//   and every entry is checked against it (the same Shabad only once per folder).
// * Compares with the copy that is online now: if the Collections changed, the version
//   is set to (online version + 1). Phones only apply a higher version.
//
// Exit codes: 0 = ready to upload, 3 = same as online (nothing to publish), 1 = error.
// How phones apply it: PrakaranRepository.syncPresets.
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

const _jsonPath = 'assets/prakarans/predefined_prakarans.json';
const _shabadsDb = 'assets/database/shabads_offline.sqlite';
const _onlineUrls = [
  'https://github.com/HackerPreetSingh/gurbani-void-search-mobile/releases/download/offline-data/predefined_prakarans.json',
  'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/predefined_prakarans.json',
];

Never _fail(String msg) {
  stderr.writeln('\n✗ $msg');
  exit(1);
}

Future<Map<String, dynamic>?> _online() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    for (final url in _onlineUrls) {
      try {
        final req = await client.getUrl(Uri.parse('$url?check=${DateTime.now().millisecondsSinceEpoch}'));
        final res = await req.close();
        if (res.statusCode == 200) return jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
        await res.drain<void>();
      } catch (_) {
        // try the next host
      }
    }
    return null;
  } finally {
    client.close(force: true);
  }
}

/// "ਪਰਮੇਸਰਿ ਦਿਤਾ ਬੰਨਾ ॥੧॥" -> "ਪਰਮੇਸਰਿ ਦਿਤਾ ਬੰਨਾ"
String _title(String gurmukhi) => gurmukhi
    .replaceAll(RegExp(r'॥\s*[੦-੯]+\s*(?=॥)'), '')
    .replaceAll(RegExp('[॥।]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

Future<void> main() async {
  final file = File(_jsonPath);
  if (!file.existsSync()) _fail('Not found: $_jsonPath');
  if (!File(_shabadsDb).existsSync()) _fail('Not found: $_shabadsDb (needed to check the Shabads).');
  final original = file.readAsStringSync();
  late final Map<String, dynamic> json;
  try {
    json = jsonDecode(original) as Map<String, dynamic>;
  } catch (e) {
    _fail('$_jsonPath is not valid JSON: $e');
  }
  final folders = (json['folders'] as List?)?.cast<Map<String, dynamic>>() ?? _fail('No "folders" list.');

  // ---- check and fill in
  final db = sqlite3.open(_shabadsDb, mode: OpenMode.readOnly);
  final errors = <String>[];
  final ids = <String>{};
  var shabadCount = 0;
  void check(Map<String, dynamic> f, String path) {
    final id = (f['id'] as String?)?.trim() ?? '';
    final name = (f['name'] as String?)?.trim() ?? '';
    final where = '$path${name.isEmpty ? '(no name)' : name}';
    if (id.isEmpty) errors.add('$where: folder has no "id"');
    if (!ids.add(id)) errors.add('$where: folder id "$id" is used twice');
    if (name.isEmpty) errors.add('$where: folder has no "name"');
    final seen = <String>{};
    for (final s in (f['shabads'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      shabadCount++;
      final verseId = s['verse_id']?.toString();
      var shabadId = s['shabad_id']?.toString();
      String? line;
      if (verseId != null) {
        final rows = db.select('SELECT shabad_id, gurmukhi FROM verses WHERE id = ?', [int.tryParse(verseId) ?? -1]);
        if (rows.isEmpty) {
          errors.add('$where: verse_id $verseId is not in the Shabads database');
          continue;
        }
        final dbShabad = '${rows.first['shabad_id']}';
        if (shabadId != null && shabadId != dbShabad) {
          errors.add('$where: verse_id $verseId belongs to Shabad $dbShabad, not $shabadId');
          continue;
        }
        shabadId = dbShabad;
        line = rows.first['gurmukhi'] as String;
      } else if (shabadId != null) {
        final rows = db.select(
            'SELECT gurmukhi FROM verses WHERE shabad_id = ? AND is_heading = 0 ORDER BY verse_order, id LIMIT 1',
            [int.tryParse(shabadId) ?? -1]);
        if (rows.isEmpty) {
          errors.add('$where: Shabad $shabadId is not in the Shabads database');
          continue;
        }
        line = rows.first['gurmukhi'] as String;
      } else {
        errors.add('$where: a Shabad entry needs "verse_id" or "shabad_id"');
        continue;
      }
      if (!seen.add(shabadId)) errors.add('$where: Shabad $shabadId is in this folder twice');
      s['shabad_id'] = shabadId;
      if ((s['title'] as String?)?.trim().isEmpty ?? true) s['title'] = _title(line);
    }
    for (final c in (f['folders'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      check(c, '$where / ');
    }
  }

  for (final f in folders) {
    check(f, '');
  }
  db.close();
  if (errors.isNotEmpty) _fail('Please fix:\n  ${errors.join('\n  ')}');

  // ---- compare with what is online
  final online = await _online();
  final onlineVersion = (online?['version'] as num?)?.toInt() ?? 0;
  final changed = online == null || jsonEncode(online['folders']) != jsonEncode(folders);
  var version = (json['version'] as num?)?.toInt() ?? 0;
  if (changed && version <= onlineVersion) version = onlineVersion + 1;
  if (!changed && version == onlineVersion) {
    stdout.writeln('\nThe Collections are the same as the published version $onlineVersion. Nothing to publish.');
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

  final before = flat(online?['folders'] as List?);
  final after = online == null ? before : flat(folders); // first publish: no list of changes
  stdout.writeln('\nCollections: ${folders.length} top-level, ${ids.length} folders, $shabadCount Shabads. '
      'Online: ${online == null ? 'none (or offline)' : 'version $onlineVersion'} → publishing version $version.');
  for (final k in after.keys.where((k) => !before.containsKey(k))) {
    stdout.writeln('  + ${after[k]}');
  }
  for (final k in before.keys.where((k) => !after.containsKey(k))) {
    stdout.writeln('  - ${before[k]}');
  }
  for (final k in after.keys.where((k) => k.startsWith('folder ') && before.containsKey(k) && before[k] != after[k])) {
    stdout.writeln('  ~ ${before[k]}  →  ${after[k]}');
  }

  json['version'] = version;
  final text = _format(json);
  if (text != original) {
    file.writeAsStringSync(text);
    stdout.writeln('✓ Updated $_jsonPath (version $version; missing ids/titles filled in, layout tidied).');
  }
}

/// Readable layout: one folder field per line, one Shabad per line.
String _format(Map<String, dynamic> json) {
  final b = StringBuffer();
  String q(Object? v) => jsonEncode(v);
  void folder(Map<String, dynamic> f, String ind, bool last) {
    b.writeln('$ind{');
    final inner = '$ind  ';
    final fields = <String>['$inner"id": ${q(f['id'])}', '$inner"name": ${q(f['name'])}'];
    final shabads = (f['shabads'] as List? ?? const []).cast<Map<String, dynamic>>();
    final subs = (f['folders'] as List? ?? const []).cast<Map<String, dynamic>>();
    if (shabads.isNotEmpty) {
      final lines = shabads.map((s) {
        final parts = ['"shabad_id": ${q(s['shabad_id'])}'];
        if (s['verse_id'] != null) parts.add('"verse_id": ${q('${s['verse_id']}')}');
        parts.add('"title": ${q(s['title'])}');
        return '$inner  { ${parts.join(', ')} }';
      }).join(',\n');
      fields.add('$inner"shabads": [\n$lines\n$inner]');
    }
    if (subs.isNotEmpty) {
      final sb = StringBuffer();
      final saved = b.toString();
      b.clear();
      for (var i = 0; i < subs.length; i++) {
        folder(subs[i], '$inner  ', i == subs.length - 1);
      }
      sb.write(b.toString());
      b
        ..clear()
        ..write(saved);
      fields.add('$inner"folders": [\n${sb.toString().trimRight()}\n$inner]');
    }
    b.writeln(fields.join(',\n'));
    b.writeln('$ind}${last ? '' : ','}');
  }

  b.writeln('{');
  b.writeln('  "version": ${json['version']},');
  b.writeln('  "folders": [');
  final folders = (json['folders'] as List).cast<Map<String, dynamic>>();
  for (var i = 0; i < folders.length; i++) {
    folder(folders[i], '    ', i == folders.length - 1);
  }
  b.writeln('  ]');
  b.writeln('}');
  return b.toString();
}
