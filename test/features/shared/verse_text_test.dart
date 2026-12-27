import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/models/gurbani_search_result.dart';
import 'package:gurbani_voice_search/features/search/shared/domain/verse_text.dart';
import 'package:gurbani_voice_search/features/settings/domain/models/display_settings.dart';

GurbaniSearchResult _v(String id, String g, {String? hi, String? en}) => GurbaniSearchResult(
      stableId: id,
      gurmukhi: g,
      sourceName: 'G',
      displayOrder: 0,
      match: SearchResultMatch.word,
      translationEnBdb: 'a meaning that must not be copied',
      transliterationHi: hi,
      transliteration: en,
    );

void main() {
  final verses = [_v('1', 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ '), _v('2', ' '), _v('3', 'ਵਾਜੇ ਨਾਦ ਅਨੇਕ ਅਸੰਖਾ')];

  test('Copy: Gurmukhi Tukks only, one per line', () {
    final c = VerseText.forClipboard(verses);
    expect(c.text, 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ\nਵਾਜੇ ਨਾਦ ਅਨੇਕ ਅਸੰਖਾ');
    expect((c.copied, c.total), (2, 2));
  });

  test('Copy: too long -> only whole Tukks that fit', () {
    final c = VerseText.forClipboard(verses, limit: 20);
    expect(c.text, 'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ');
    expect((c.copied, c.total), (1, 2));
  });

  group('Gurmukhi switched off', () {
    final both = [
      _v('1', 'ਸੋ ਦਰੁ', hi: 'सो दरु', en: 'so dar'),
      _v('2', 'ਕੇਹਾ', hi: 'केहा', en: 'kehaa'),
    ];
    final d = DisplaySettings.defaults();

    test('Gurmukhi on: Copy stays Gurmukhi even with transliterations shown', () {
      final s = d.copyWith(showHindi: true, showTransliteration: true);
      expect(VerseText.forClipboard(both, settings: s).text, 'ਸੋ ਦਰੁ\nਕੇਹਾ');
    });

    test('Hindi only: Copy takes the Hindi transliteration', () {
      final s = d.copyWith(showGurmukhi: false, showHindi: true);
      expect(VerseText.forClipboard(both, settings: s).text, 'सो दरु\nकेहा');
      expect(VerseText.showsGurmukhi(both.first, s), isFalse);
    });

    test('Hindi + English: both per Tukk, blank line between Tukks', () {
      final s = d.copyWith(showGurmukhi: false, showHindi: true, showTransliteration: true);
      expect(VerseText.forClipboard(both, settings: s).text, 'सो दरु\nso dar\n\nकेहा\nkehaa');
    });

    test('A Tukk without the shown transliteration keeps its Gurmukhi', () {
      final s = d.copyWith(showGurmukhi: false, showHindi: true);
      final noHindi = _v('3', 'ਵਾਜੇ', en: 'vaaje');
      expect(VerseText.showsGurmukhi(noHindi, s), isTrue);
      expect(VerseText.copyText(noHindi, s), 'ਵਾਜੇ');
    });

    test('All three off in a saved file -> Gurmukhi on again', () {
      final json = d.copyWith(showGurmukhi: false).toJson();
      expect(DisplaySettings.fromJson(json).showGurmukhi, isTrue);
      expect(DisplaySettings.fromJson({}).showGurmukhi, isTrue);
      expect(d.copyWith(showGurmukhi: false, showHindi: true).gurbaniTextsOn, 1);
    });
  });

  group('Pinch zooms all visible texts', () {
    final start = DisplaySettings.defaults().copyWith(
      showHindi: true,
      showPunjabiMeaning: true,
      fontSizeGurmukhi: 30,
      fontSizeHindi: 22,
      fontSizePunjabiMeaning: 50,
      fontSizeEnglish: 18,
    );

    test('every visible text = start size x scale; hidden texts unchanged', () {
      final z = start.zoomedFrom(start, 1.1);
      expect(z.fontSizeGurmukhi, closeTo(33, 0.001));
      expect(z.fontSizeHindi, closeTo(24.2, 0.001));
      expect(z.fontSizePunjabiMeaning, closeTo(55, 0.001));
      expect(z.fontSizeEnglish, 18); // English transliteration is off
    });

    test('a text at its limit stops, the others keep growing', () {
      final z = start.zoomedFrom(start, 2);
      expect(z.fontSizePunjabiMeaning, DisplaySettings.maxFontSize); // 100 -> 60
      expect(z.fontSizeGurmukhi, 60); // still below its own max (80)
      expect(z.fontSizeHindi, 44);
      final more = start.zoomedFrom(start, 3);
      expect(more.fontSizeGurmukhi, DisplaySettings.maxFontSizeGurmukhi);
      expect(more.fontSizeHindi, DisplaySettings.maxFontSize);
    });

    test('shrinking stops at the smallest size', () {
      final z = start.zoomedFrom(start, 0.3);
      expect(z.fontSizeHindi, DisplaySettings.minFontSize);
      expect(z.fontSizePunjabiMeaning, 15);
    });

    test('Gurmukhi off: its size stays', () {
      final off = start.copyWith(showGurmukhi: false);
      expect(off.zoomedFrom(off, 1.5).fontSizeGurmukhi, 30);
    });
  });
}
