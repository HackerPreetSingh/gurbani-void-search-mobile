import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/database/contains_index.dart';
import 'package:gurbani_voice_search/features/search/domain/services/gurmukhi_processor.dart';
import 'package:gurbani_voice_search/features/search/domain/services/search_query_builder.dart';
import 'package:sqlite3/sqlite3.dart';

/// The contains index must find exactly the same Tukks as the plain LIKE search,
/// for the same conditions the search builds (sqlite_punjabi_search_repository).
List<(String, List<Object?>)> _conditions(String typed) {
  final out = <(String, List<Object?>)>[];
  final pa = GurmukhiProcessor.extractPunjabiInitials(typed);
  if (pa.isNotEmpty) out.add(('initials_pa LIKE ?', ['%$pa%']));
  final variations = {for (final v in GurmukhiProcessor.generatePhoneticVariations(typed)) v.toLowerCase()}.toList();
  if (variations.isNotEmpty && RegExp(r'^[a-zA-Z]+$').hasMatch(typed)) {
    out.add(('(${variations.map((_) => 'initials_en LIKE ?').join(' OR ')})', [for (final v in variations) '%$v%']));
  }
  final bindi = SearchQueryBuilder.buildBindiQuery(GurmukhiProcessor.queryToFirstLetterStr(typed));
  out.add((bindi['condition'] as String, List<Object?>.from(bindi['parameters'] as List)));
  return out;
}

void _expectSame(Database db, String typed, {String extra = ''}) {
  for (final (cond, params) in _conditions(typed)) {
    final plain = db.select('SELECT id FROM verses WHERE ($cond)$extra ORDER BY id', params);
    final indexed = db.select('SELECT id FROM verses WHERE (${ContainsIndex.match(cond)})$extra ORDER BY id', params);
    expect([for (final r in indexed) r['id']], [for (final r in plain) r['id']], reason: '"$typed": $cond');
  }
}

void main() {
  test('contains index = plain search (small database)', () {
    final db = sqlite3.openInMemory();
    db.execute('CREATE TABLE verses (id INTEGER PRIMARY KEY, initials_pa TEXT, initials_en TEXT, '
        'first_letter_str TEXT, source_id TEXT, is_heading INTEGER)');
    final rows = [
      ['ਸਸਗਕਸ', 'sssgks', ',115,115,103,107,115'],
      ['ਕਸਦਸਨ', 'ksdsn', ',107,115,100,115,110'],
      ['ਹਰਮਨ', 'hrmn', ',104,114,109,110'],
      ['ਗਰਪਸ', 'grps', ',103,114,112,115'],
      ['ਜਪ', 'jp', ',106,112'],
    ];
    for (var i = 0; i < rows.length; i++) {
      db.execute('INSERT INTO verses VALUES (?, ?, ?, ?, ?, 0)', [i + 1, ...rows[i], i.isEven ? 'G' : 'D']);
    }
    db.execute(ContainsIndex.createSql);
    db.execute(ContainsIndex.rebuildSql);
    for (final typed in ['ਸਦਸ', 'ਸਗਕ', 'ਰਮਨ', 'ਸਸਗ', 'sds', 'SDS', 'rmn', 'gks', 'ਜਪ', 'xyz']) {
      _expectSame(db, typed);
      _expectSame(db, typed, extra: " AND source_id = 'G'");
    }
    db.close();
  });

  final dbFile = File('assets/database/shabads_offline.sqlite');
  final hasIndex = dbFile.existsSync() &&
      (() {
        final db = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
        try {
          return db.select("SELECT 1 FROM sqlite_master WHERE name = '${ContainsIndex.table}'").isNotEmpty;
        } finally {
          db.close();
        }
      })();

  test('contains index = plain search (real Shabad database)', () {
    final db = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
    for (final typed in ['ਸਦਸ', 'ਹਰਮ', 'ਗਰਪ', 'ਸਤਨਕਪ', 'ਮਨਹ', 'sds', 'hrm', 'srs', 'kejjb', 'sgepjc']) {
      _expectSame(db, typed, extra: ' AND is_heading = 0');
      _expectSame(db, typed, extra: " AND source_id = 'D'");
    }
    db.close();
  }, skip: hasIndex ? false : 'Shabad database without the contains index');
}
