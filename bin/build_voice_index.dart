// Precomputes the offline voice-search index inside shabads_offline.sqlite.
//
//   dart run bin/build_voice_index.dart [path/to/shabads_offline.sqlite]
//
// ADDITIVE ONLY — existing columns/rows are never modified:
//   * verses.voice_key  (new column)  folded Gurmukhi used for matching
//   * voice_trigrams    (new table)   3-letter chunk -> verse ids (Int32 LE blob)
//   * voice_blobs       (new table)   'tri_counts': Uint16 per verse id
//   * db_meta           (new table)   voice_index_version, built_at
// Safe to re-run: the new column is recomputed and the new tables are rebuilt.
// Design notes: docs/flows/shabad/voice_search_matching.md
import 'dart:io';
import 'dart:typed_data';

import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_text.dart';
import 'package:sqlite3/sqlite3.dart';

void main(List<String> args) {
  final path = args.isNotEmpty ? args.first : 'assets/database/shabads_offline.sqlite';
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Database not found: $path');
    exit(1);
  }
  final sizeBefore = file.lengthSync();
  final sw = Stopwatch()..start();
  final db = sqlite3.open(path);

  final cols = db.select('PRAGMA table_info(verses)').map((r) => r['name'] as String).toSet();
  if (!cols.contains('voice_key')) {
    db.execute('ALTER TABLE verses ADD COLUMN voice_key TEXT');
  }

  // 1. voice_key for every line + trigram postings
  final rows = db.select('SELECT id, gurmukhi FROM verses ORDER BY id');
  var maxId = 0;
  final postings = <int, List<int>>{};
  final triCounts = <int, int>{};
  final update = db.prepare('UPDATE verses SET voice_key = ? WHERE id = ?');
  db.execute('BEGIN');
  for (final r in rows) {
    final id = r['id'] as int;
    if (id > maxId) maxId = id;
    final key = VoiceText.fold((r['gurmukhi'] as String?) ?? '');
    update.execute([key, id]);
    if (key.isEmpty) continue;
    final codes = VoiceText.trigramCodes(key);
    triCounts[id] = codes.length;
    for (final c in codes) {
      (postings[c] ??= <int>[]).add(id);
    }
  }
  db.execute('COMMIT');
  update.close();

  // 2. new tables (rebuilt from scratch each run)
  db.execute('DROP TABLE IF EXISTS voice_trigrams');
  db.execute('CREATE TABLE voice_trigrams (code INTEGER PRIMARY KEY, ids BLOB NOT NULL)');
  db.execute('DROP TABLE IF EXISTS voice_blobs');
  db.execute('CREATE TABLE voice_blobs (name TEXT PRIMARY KEY, data BLOB NOT NULL)');
  db.execute('CREATE TABLE IF NOT EXISTS db_meta (key TEXT PRIMARY KEY, value TEXT)');

  final insertTri = db.prepare('INSERT INTO voice_trigrams (code, ids) VALUES (?, ?)');
  db.execute('BEGIN');
  var totalPostings = 0;
  postings.forEach((code, ids) {
    totalPostings += ids.length;
    final bytes = ByteData(ids.length * 4);
    for (var i = 0; i < ids.length; i++) {
      bytes.setInt32(i * 4, ids[i], Endian.little);
    }
    insertTri.execute([code, bytes.buffer.asUint8List()]);
  });
  insertTri.close();

  final counts = ByteData((maxId + 1) * 2);
  triCounts.forEach((id, n) => counts.setUint16(id * 2, n > 0xFFFF ? 0xFFFF : n, Endian.little));
  db.execute('INSERT INTO voice_blobs (name, data) VALUES (?, ?)', ['tri_counts', counts.buffer.asUint8List()]);

  db.execute("INSERT OR REPLACE INTO db_meta (key, value) VALUES ('voice_index_version', ?)", ['${VoiceText.version}']);
  db.execute("INSERT OR REPLACE INTO db_meta (key, value) VALUES ('voice_index_built_at', ?)", [DateTime.now().toUtc().toIso8601String()]);
  db.execute('COMMIT');

  db.execute('VACUUM');
  db.close();

  final sizeAfter = file.lengthSync();
  String mb(int b) => (b / 1e6).toStringAsFixed(1);
  print('Voice index built in ${sw.elapsed.inSeconds}s');
  print('  lines: ${rows.length}, trigrams: ${postings.length}, postings: $totalPostings');
  print('  database: ${mb(sizeBefore)} MB -> ${mb(sizeAfter)} MB (+${mb(sizeAfter - sizeBefore)} MB)');
}
