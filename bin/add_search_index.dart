// Adds the "contains" search index to built databases: an FTS5 trigram table
// (verses_fts) over verses.initials_pa, initials_en and first_letter_str.
// Search then finds initials from the middle of a Tukk ("%ਸਦਸ%") through the
// index instead of reading every Tukk (~45 ms -> ~1 ms on a Mac).
// Additive: a new table only; no existing data changes. The app checks that the
// table exists and falls back to the old search when it doesn't.
//
//   dart run bin/add_search_index.dart [db paths…]
//   (default: both databases in assets/database/; run after mark_headings.dart)
//
// Afterwards it checks that the index finds exactly the same Tukks as the old
// search for a set of patterns taken from the database itself; a difference
// stops the build (exit code 1).
import 'dart:io';

import 'package:gurbani_voice_search/core/database/contains_index.dart';
import 'package:sqlite3/sqlite3.dart';

const _columns = ContainsIndex.columns;

void main(List<String> args) {
  final paths = args.isNotEmpty
      ? args
      : ['assets/database/shabads_offline.sqlite', 'assets/database/nitnem_offline.sqlite'];
  for (final path in paths) {
    final db = sqlite3.open(path);
    try {
      final watch = Stopwatch()..start();
      db.execute('DROP TABLE IF EXISTS ${ContainsIndex.table}');
      db.execute(ContainsIndex.createSql);
      db.execute(ContainsIndex.rebuildSql);
      db.execute("INSERT INTO ${ContainsIndex.table}(${ContainsIndex.table}) VALUES('optimize')");
      final problems = _check(db);
      if (problems.isNotEmpty) {
        stderr.writeln('$path: search index differs from the old search:\n  ${problems.join('\n  ')}');
        exitCode = 1;
        return;
      }
      db.execute('VACUUM');
      final mb = File(path).lengthSync() / 1e6;
      print('$path: search index added and checked in ${watch.elapsedMilliseconds} ms '
          '(${mb.toStringAsFixed(1)} MB)');
    } finally {
      db.close();
    }
  }
}

/// Same Tukks with and without the index, for 3- to 6-letter pieces taken from
/// the middle of real Tukks (every 997th), per column, plus upper case English.
List<String> _check(Database db) {
  final problems = <String>[];
  final samples = db.select('SELECT ${_columns.join(', ')} FROM verses WHERE id % 997 = 0');
  var checked = 0;
  for (final row in samples) {
    for (final col in _columns) {
      final value = row[col] as String?;
      if (value == null || value.runes.length < 4) continue;
      final chars = value.runes.toList();
      final len = col == 'first_letter_str' ? 8 : 3 + chars.length % 4;
      if (chars.length <= len) continue;
      final start = 1 + (chars.length - len - 1) % (chars.length - len);
      final piece = String.fromCharCodes(chars.sublist(start, start + len));
      final patterns = ['%$piece%', if (col == 'initials_en') '%${piece.toUpperCase()}%'];
      for (final p in patterns) {
        final old = db.select('SELECT id FROM verses WHERE $col LIKE ? ORDER BY id', [p]);
        final fts = db.select(
          'SELECT id FROM verses WHERE ${ContainsIndex.match('$col LIKE ?')} ORDER BY id',
          [p],
        );
        checked++;
        final a = [for (final r in old) r['id']].join(',');
        final b = [for (final r in fts) r['id']].join(',');
        if (a != b) problems.add('$col LIKE $p: old ${old.length}, index ${fts.length}');
      }
    }
  }
  print('  checked $checked patterns');
  return problems;
}
