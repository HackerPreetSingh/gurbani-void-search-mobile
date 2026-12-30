import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/services/roman_to_gurmukhi.dart';

void main() {
  test('romanized Punjabi (Apple SpeechTranscriber pa-IN) -> Gurmukhi for the matcher', () {
    expect(RomanToGurmukhi.convert('tera'), 'ਤੇਰਾ'); // word-final a = ਾ
    expect(RomanToGurmukhi.convert('pyare'), 'ਪਿਆਰੇ'); // glide: "ya" = ਿਆ
    expect(RomanToGurmukhi.convert('Gobind Singh'), 'ਗੋਬਿੰਦ ਸਿੰਘ'); // n before a consonant = ੰ
    expect(RomanToGurmukhi.convert('Ikk daan'), 'ਇਕ ਦਾਨ'); // doubled letter, aa
    expect(RomanToGurmukhi.convert('vaseya'), 'ਵਸਿਆ');
  });

  test('only Latin text is treated as romanized', () {
    expect(RomanToGurmukhi.isRoman('taati vaao'), isTrue);
    expect(RomanToGurmukhi.isRoman('ਤਾਤੀ ਵਾਉ'), isFalse);
    expect(RomanToGurmukhi.isRoman('तेरा'), isFalse);
  });
}
