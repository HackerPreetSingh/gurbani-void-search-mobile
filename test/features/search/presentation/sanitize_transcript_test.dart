import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/presentation/providers/voice_search_provider.dart';

void main() {
  group('VoiceSearchNotifier.sanitizeTranscript', () {
    test('drops a broken first word left by a split character (Whisper)', () {
      expect(
        VoiceSearchNotifier.sanitizeTranscript('�ਾਮ ਦੁਖ ਦਾਰੂ ਸੁਖ ਰੋਗ ਭਇਆ'),
        'ਦੁਖ ਦਾਰੂ ਸੁਖ ਰੋਗ ਭਇਆ',
      );
    });

    test('strips punctuation such as the leading "!" Whisper adds', () {
      expect(VoiceSearchNotifier.sanitizeTranscript('!ਤਾਤੀ ਵਾਉ ਨ ਲਗਈ'), 'ਤਾਤੀ ਵਾਉ ਨ ਲਗਈ');
    });

    test('keeps words with vowel signs inside them', () {
      expect(VoiceSearchNotifier.sanitizeTranscript('ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ'), 'ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ');
    });

    test('converts Devanagari (Apple Hindi recognizer) to Gurmukhi', () {
      expect(VoiceSearchNotifier.sanitizeTranscript('दुख दारू'), 'ਦੁਖ ਦਾਰੂ');
    });
  });
}
