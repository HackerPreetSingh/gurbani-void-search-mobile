import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/models/gurbani_search_result.dart';
import 'package:gurbani_voice_search/features/search/shared/domain/verse_text.dart';
import 'package:gurbani_voice_search/features/settings/domain/models/display_settings.dart';

GurbaniSearchResult _v(String id, String g, {String? en, String? translit}) => GurbaniSearchResult(
      stableId: id,
      gurmukhi: g,
      sourceName: 'G',
      displayOrder: 0,
      match: SearchResultMatch.word,
      translationEnBdb: en,
      transliteration: translit,
    );

void main() {
  final verses = [
    _v('1', 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ ', en: 'Where is that Gate', translit: 'so dhar teraa kehaa'),
    _v('2', 'ਵਾਜੇ ਨਾਦ ਅਨੇਕ ਅਸੰਖਾ', en: 'null'),
  ];

  test('Copy Gurbani: Gurmukhi lines only', () {
    expect(VerseText.gurmukhiOnly(verses), 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ\nਵਾਜੇ ਨਾਦ ਅਨੇਕ ਅਸੰਖਾ');
  });

  test('Copy all: only what is switched on, no "null" texts', () {
    final s = DisplaySettings.defaults().copyWith(showEnglishMeaning: true, showTransliteration: false);
    expect(
      VerseText.everythingShown(verses, s),
      'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ\nWhere is that Gate\n\nਵਾਜੇ ਨਾਦ ਅਨੇਕ ਅਸੰਖਾ',
    );
  });
}
