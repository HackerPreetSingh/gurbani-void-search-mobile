import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/services/gurmukhi_processor.dart';
import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_scorer.dart';
import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_text.dart';

void main() {
  group('VoiceText.fold', () {
    test('merges recognizer spellings with Gurbani spellings', () {
      // recognizer output vs Gurbani text fold to the same key
      expect(VoiceText.fold('ਮਾਂਗਉ ਰਾਮ ਤੇ ਇੱਕ ਦਾਨ'), VoiceText.fold('ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕੁ ਦਾਨੁ ॥'));
      expect(VoiceText.fold('ਸ਼ੁਭ'), VoiceText.fold('ਸੁਭ'));
      expect(VoiceText.fold('ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ'), 'ਪਾਰਬਰਹਮ ਸਰਨਾਇ');
    });

    test('keeps vowels (no consonant skeleton)', () {
      expect(VoiceText.fold('ਰਾਮ'), isNot(VoiceText.fold('ਰਮ')));
    });

    test('drops dandas and verse numbers', () {
      expect(VoiceText.fold('ਹੈ ਭੀ ਸਚੁ ਨਾਨਕ ਹੋਸੀ ਭੀ ਸਚੁ ॥੧॥'), 'ਹੈ ਭਿ ਸਚ ਨਾਨਕ ਹੋਸਿ ਭਿ ਸਚ');
    });
  });

  test('fallback (web / old DB): spoken sentence -> folded first letters BaniDB accepts', () {
    // Verified against api.banidb.com: "ਅਗਕਬਬਜ" finds ਐਸੇ ਗੁਰ ਕਉ ਬਲਿ ਬਲਿ ਜਾਈਐ.
    expect(GurmukhiProcessor.extractPunjabiInitials('ਐਸੇ ਗੁਰ ਕੋ ਬਲ ਬਲ ਜਾਈਏ'), 'ਅਗਕਬਬਜ');
  });

  group('VoiceScorer', () {
    double s(String spoken, String line) =>
        VoiceScorer.score(VoiceText.fold(spoken), VoiceText.foldWords(spoken), VoiceText.fold(line));

    test('lines with identical first letters are told apart', () {
      const spoken = 'ਸਤਿਗੁਰ ਆਇਓ ਸਰਣਿ ਤੁਹਾਰੀ';
      expect(s(spoken, 'ਸਤਿਗੁਰ ਆਇਓ ਸਰਣਿ ਤੁਹਾਰੀ ॥'), greaterThan(s(spoken, 'ਸਾਧਸੰਗਿ ਅਗਨਿ ਸਾਗਰੁ ਤਰਹੁ ॥')));
    });

    test('tolerates merged words and wrong letters', () {
      const spoken = 'ਦੇਹ ਸ਼ਿਵਾ ਬਰਮੋਹਿ ਇਹੈ ਸ਼ੁਭ ਕਰਮਨ ਤੇ ਕਬਹੂ ਨ ਡਰੋ';
      expect(s(spoken, 'ਦੇਹ ਸਿਵਾ ਬਰੁ ਮੋਹਿ ਇਹੈ ਸੁਭ ਕਰਮਨ ਤੇ ਕਬਹੂੰ ਨ ਟਰੋ ॥'), greaterThan(1.2));
    });

    test('a spoken half line matches its full line', () {
      expect(s('ਸੋ ਦਰੁ ਕੇਹਾ', 'ਸੋ ਦਰੁ ਕੇਹਾ ਸੋ ਘਰੁ ਕੇਹਾ ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮਾਲੇ ॥'),
          greaterThan(s('ਸੋ ਦਰੁ ਕੇਹਾ', 'ਸੋ ਘਰੁ ਗਾਵਹਿ ਤੇਰੇ ॥')));
    });
  });
}
