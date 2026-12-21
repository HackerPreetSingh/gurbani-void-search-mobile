import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/models/gurbani_search_result.dart';
import 'package:gurbani_voice_search/features/search/shared/domain/verse_text.dart';

GurbaniSearchResult _v(String id, String g) => GurbaniSearchResult(
      stableId: id,
      gurmukhi: g,
      sourceName: 'G',
      displayOrder: 0,
      match: SearchResultMatch.word,
      translationEnBdb: 'a meaning that must not be copied',
    );

void main() {
  final verses = [_v('1', 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ '), _v('2', ' '), _v('3', 'ਵਾਜੇ ਨਾਦ ਅਨੇਕ ਅਸੰਖਾ')];

  test('Copy: Gurmukhi Tukks only, one per line', () {
    final c = VerseText.gurmukhiForClipboard(verses);
    expect(c.text, 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ\nਵਾਜੇ ਨਾਦ ਅਨੇਕ ਅਸੰਖਾ');
    expect((c.copied, c.total), (2, 2));
  });

  test('Copy: too long -> only whole Tukks that fit', () {
    final c = VerseText.gurmukhiForClipboard(verses, limit: 20);
    expect(c.text, 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ');
    expect((c.copied, c.total), (1, 2));
  });
}
