import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/bani/domain/bani_outline.dart';
import 'package:gurbani_voice_search/features/search/domain/models/bani.dart';
import 'package:gurbani_voice_search/features/search/domain/models/gurbani_search_result.dart';

BaniVerse _v(int i, String text, {int header = 0, int? paragraph}) => BaniVerse(
      sequenceOrder: i,
      header: header,
      existsSGPC: true,
      existsTaksal: true,
      paragraph: paragraph,
      verse: GurbaniSearchResult(
          stableId: '$i', gurmukhi: text, sourceName: 'G', displayOrder: i, match: SearchResultMatch.word),
    );

class _User extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;
  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}

void main() {
  test('Japji-like Bani: one heading, numbered stanzas, Mangal starts the first part', () {
    final outline = buildBaniOutline([
      _v(0, 'ੴ ਸਤਿ ਨਾਮੁ ਕਰਤਾ ਪੁਰਖੁ', header: 1, paragraph: 1),
      _v(1, '॥ ਜਪੁ ॥', header: 2, paragraph: 2),
      _v(2, 'ਆਦਿ ਸਚੁ ਜੁਗਾਦਿ ਸਚੁ ॥', paragraph: 3),
      _v(3, 'ਹੈ ਭੀ ਸਚੁ ਨਾਨਕ ਹੋਸੀ ਭੀ ਸਚੁ ॥੧॥', paragraph: 3),
      _v(4, 'ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ॥', paragraph: 4),
      _v(5, 'ਹੁਕਮਿ ਰਜਾਈ ਚਲਣਾ ਨਾਨਕ ਲਿਖਿਆ ਨਾਲਿ ॥੧॥', paragraph: 4),
      _v(6, 'ਹੁਕਮੀ ਹੋਵਨਿ ਆਕਾਰ ॥', paragraph: 5),
      _v(7, 'ਨਾਨਕ ਹੁਕਮੈ ਜੇ ਬੁਝੈ ਤ ਹਉਮੈ ਕਹੈ ਨ ਕੋਇ ॥੨॥', paragraph: 5),
    ]);
    expect(outline, hasLength(1));
    expect(outline.single.title, 'ਜਪੁ');
    expect(outline.single.index, 0);
    expect(outline.single.stanzas.map((s) => (s.index, s.number, s.firstLine)), [
      (2, '੧', 'ਆਦਿ ਸਚੁ ਜੁਗਾਦਿ ਸਚੁ'),
      (4, '੧', 'ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ'),
      (6, '੨', 'ਹੁਕਮੀ ਹੋਵਨਿ ਆਕਾਰ'),
    ]);
  });

  test('Sukhmani-like Bani: title + Salok + Ashtapadi become numbered Ashtapadis', () {
    // Pauri lines here do not end with ॥N॥, so each paragraph is one stanza.
    final verses = <BaniVerse>[
      _v(0, 'ਗਉੜੀ ਸੁਖਮਨੀ ਮਃ ੫ ॥', header: 2, paragraph: 1),
      _v(1, 'ੴ ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥', header: 1, paragraph: 2),
    ];
    var p = 3;
    for (var a = 0; a < 5; a++) {
      verses.add(_v(verses.length, 'ਸਲੋਕੁ ॥', header: 2, paragraph: p++));
      verses.add(_v(verses.length, 'ਸਲੋਕ ਲਾਈਨ $a ॥੧॥', paragraph: p++));
      verses.add(_v(verses.length, 'ਅਸਟਪਦੀ ॥', header: 2, paragraph: p++));
      for (var s = 1; s <= 2; s++) {
        verses.add(_v(verses.length, 'ਪਉੜੀ $a $s ॥', paragraph: p));
        verses.add(_v(verses.length, 'ਅੰਤ ॥$s॥', paragraph: p++));
      }
    }
    final outline = buildBaniOutline(verses);
    expect(outline.map((s) => s.title), ['ਅਸਟਪਦੀ ੧', 'ਅਸਟਪਦੀ ੨', 'ਅਸਟਪਦੀ ੩', 'ਅਸਟਪਦੀ ੪', 'ਅਸਟਪਦੀ ੫']);
    expect(outline.first.index, 0); // starts at the Bani's title
    expect(outline[1].index, verses.indexWhere((v) => v.verse.gurmukhi == 'ਸਲੋਕ ਲਾਈਨ 1 ॥੧॥') - 1); // at its Salok
    expect(outline.first.stanzas.map((s) => s.firstLine), ['ਸਲੋਕ ਲਾਈਨ 0', 'ਪਉੜੀ 0 1', 'ਪਉੜੀ 0 2']);
  });

  // Checks against the real Nitnem database when it is present (it is not in git).
  final dbFile = File('assets/database/nitnem_offline.sqlite');
  test('real Nitnem DB: Sukhmani has 24 Ashtapadis, Japji its Pauris', () async {
    final db = NativeDatabase(dbFile);
    await db.ensureOpen(_User());
    Future<List<BaniVerse>> bani(int id) async => (await db.runSelect(
          'SELECT bv.header, bv.paragraph, v.gurmukhi FROM bani_verses bv JOIN verses v ON v.id = bv.verse_id '
          'WHERE bv.bani_id = ? AND bv.exists_sgpc = 1 ORDER BY bv.sequence_order',
          [id],
        ))
            .indexed
            .map((e) => _v(e.$1, e.$2['gurmukhi'] as String,
                header: e.$2['header'] as int, paragraph: e.$2['paragraph'] as int?))
            .toList();

    final sukhmani = buildBaniOutline(await bani(31));
    expect(sukhmani, hasLength(24));
    expect(sukhmani.first.title, 'ਅਸਟਪਦੀ ੧');
    expect(sukhmani.last.title, 'ਅਸਟਪਦੀ ੨੪');
    expect(sukhmani.every((s) => s.stanzas.length >= 8), isTrue);

    final japji = buildBaniOutline(await bani(2));
    expect(japji.expand((s) => s.stanzas).length, greaterThanOrEqualTo(39));

    // Asa di Vaar: 24 Chhants, each with its Saloks and Pauri (Pauri 24 in Chant 24).
    final asaDiVaar = buildBaniOutline(await bani(90));
    expect(asaDiVaar.map((s) => s.title), [for (var n = 1; n <= 24; n++) 'Chant $n']);
    expect(asaDiVaar[1].stanzas.first.firstLine, startsWith('ਹਰਿ ਪ੍ਰੇਮ ਬਾਣੀ ਮਨੁ ਮਾਰਿਆ'));
    expect(asaDiVaar.last.stanzas.last.number, '੨੪');
    await db.close();
  }, skip: !dbFile.existsSync());
}
