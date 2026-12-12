import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/services/devanagari_to_gurmukhi.dart';
import 'package:gurbani_voice_search/features/search/presentation/providers/voice_search_provider.dart';

void main() {
  test('converts Hindi transcript of a Gurbani line to Gurmukhi', () {
    expect(DevanagariToGurmukhi.convert('ताती वाउ न लगई पारब्रहम सरणाई'), 'ਤਾਤੀ ਵਾਉ ਨ ਲਗਈ ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ');
    expect(DevanagariToGurmukhi.convert('मांगउ राम ते इक दान'), 'ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕ ਦਾਨ');
  });

  test('maps letters Gurmukhi lacks to the nearest sound', () {
    expect(DevanagariToGurmukhi.convert('ऋषि'), 'ਰਿਸ਼ਿ');
    expect(DevanagariToGurmukhi.convert('ॐ'), 'ੴ');
  });

  test('leaves Gurmukhi and English untouched', () {
    expect(DevanagariToGurmukhi.convert('ਸੋ ਦਰੁ ਕੇਹਾ'), 'ਸੋ ਦਰੁ ਕੇਹਾ');
    expect(DevanagariToGurmukhi.convert('so dar'), 'so dar');
  });

  test('voice transcript sanitizer keeps converted Gurmukhi', () {
    expect(VoiceSearchNotifier.sanitizeTranscript('हमरी करो हाथ दै रछा।'), 'ਹਮਰੀ ਕਰੋ ਹਾਥ ਦੈ ਰਛਾ');
  });
}
