import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/services/gurmukhi_processor.dart';
import 'package:gurbani_voice_search/features/search/presentation/providers/voice_search_provider.dart';

void main() {
  group('GurmukhiProcessor.romanPhraseInitials', () {
    test('reduces a spoken English phrase to word initials (initials_en)', () {
      expect(GurmukhiProcessor.romanPhraseInitials('maangau raam te ik daan'), 'mrtid');
      expect(GurmukhiProcessor.romanPhraseInitials('Sabh Teree Too Sabhanee Dhiaaiaa'), 'sttsd');
    });

    test('leaves typed initials untouched', () {
      expect(GurmukhiProcessor.romanPhraseInitials('kkdpen'), isNull);
      expect(GurmukhiProcessor.romanPhraseInitials('kkdp en'), isNull);
      expect(GurmukhiProcessor.romanPhraseInitials('waheguru'), isNull);
    });

    test('ignores Gurmukhi input', () {
      expect(GurmukhiProcessor.romanPhraseInitials('ਮਾਂਗਉ ਰਾਮ'), isNull);
    });
  });

  test('spoken Gurmukhi phrase maps to initials_pa', () {
    expect(GurmukhiProcessor.extractPunjabiInitials('ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕੁ ਦਾਨੁ'), 'ਮਰਤੲਦ');
  });

  test('VoiceSearchNotifier.sanitizeTranscript strips punctuation, keeps scripts', () {
    expect(VoiceSearchNotifier.sanitizeTranscript("  maangau, raam's te!  "), 'maangau raam s te');
    expect(VoiceSearchNotifier.sanitizeTranscript('ਮਾਂਗਉ ਰਾਮ ।'), 'ਮਾਂਗਉ ਰਾਮ');
  });
}
