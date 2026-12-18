/// Romanized Punjabi/Hindi (as Apple's SpeechTranscriber writes it for pa-IN / hi-IN,
/// e.g. "balehari kudrat vaseya tera ant na jayi") -> approximate Gurmukhi for the
/// voice matcher ("ਬਲੇਹਾਰੀ ਕੁਦਰਤ ਵਸਿਆ ਤੇਰਾ ਅੰਤ ਨਾ ਜਈ").
///
/// Exactness is not needed: the matcher folds ਿ/ੀ, ੁ/ੂ, ਸ/ਸ਼, ਨ/ਣ, ੰ/ਂ/ੱ together and
/// scores by similarity. The rules follow common Punjabi romanization:
/// * word-final "a" is ਾ (tera -> ਤੇਰਾ), inside a word "a" is the inherent vowel;
/// * consonant + "y"/"e"+"y" + vowel is ਿ + vowel (pyare -> ਪਿਆਰੇ, vaseya -> ਵਸਿਆ);
/// * "n"/"m" before a consonant is ੰ (singh -> ਸਿੰਘ, ang -> ਅੰਗ);
/// * doubled letters are single (Ikk -> ਇਕ).
abstract final class RomanToGurmukhi {
  static bool isRoman(String text) => RegExp('[A-Za-z]').hasMatch(text) && !RegExp('[਀-੿ऀ-ॿ]').hasMatch(text);

  static String convert(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z\s]"), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map(_word)
      .join(' ');

  // Longest first.
  static const _consonants = <String, String>{
    'chh': 'ਛ', 'kh': 'ਖ', 'gh': 'ਘ', 'ch': 'ਚ', 'jh': 'ਝ', 'th': 'ਥ', 'dh': 'ਧ',
    'ph': 'ਫ', 'bh': 'ਭ', 'sh': 'ਸ਼', 'rh': 'ੜ',
    'k': 'ਕ', 'g': 'ਗ', 'c': 'ਕ', 'j': 'ਜ', 't': 'ਤ', 'd': 'ਦ', 'n': 'ਨ', 'p': 'ਪ', 'b': 'ਬ',
    'm': 'ਮ', 'y': 'ਯ', 'r': 'ਰ', 'l': 'ਲ', 'v': 'ਵ', 'w': 'ਵ', 's': 'ਸ', 'h': 'ਹ',
    'f': 'ਫ', 'z': 'ਜ਼', 'q': 'ਕ', 'x': 'ਕਸ',
  };

  /// Vowel spellings, longest first: (roman, sign after a consonant, letter on its own).
  static const _vowels = <(String, String, String)>[
    ('aa', 'ਾ', 'ਆ'), ('ai', 'ੈ', 'ਐ'), ('au', 'ੌ', 'ਔ'), ('ee', 'ੀ', 'ਈ'), ('ii', 'ੀ', 'ਈ'),
    ('oo', 'ੂ', 'ਊ'), ('ou', 'ੌ', 'ਔ'), ('a', '', 'ਅ'), ('e', 'ੇ', 'ਏ'), ('i', 'ਿ', 'ਇ'),
    ('o', 'ੋ', 'ਓ'), ('u', 'ੁ', 'ਉ'),
  ];

  static bool _isVowelAt(String w, int i) => i < w.length && 'aeiou'.contains(w[i]);

  static String _word(String w) {
    // Doubled consonants are one sound (Ikk, pyaara stays: vowels are handled below).
    w = w.replaceAllMapped(RegExp(r'([bcdfghjklmnpqrstvwxyz])\1'), (m) => m[1]!);
    final out = StringBuffer();
    var afterConsonant = false;
    var i = 0;
    while (i < w.length) {
      // Nasal before a consonant (not at the end): tippi.
      if ((w[i] == 'n' || (w[i] == 'm' && i + 1 < w.length && 'bp'.contains(w[i + 1]))) &&
          i > 0 &&
          i + 1 < w.length &&
          !_isVowelAt(w, i + 1) &&
          w[i + 1] != 'y' &&
          !(w[i] == 'n' && w[i + 1] == 'h')) {
        out.write('ੰ');
        afterConsonant = false;
        i++;
        continue;
      }
      // Glide: consonant + (e|i)? + y + vowel  ->  ਿ + independent vowel (pyare, vaseya, kiya).
      if (afterConsonant) {
        final glide = RegExp(r'(?:e|i)?y(?=[aeiou])').matchAsPrefix(w, i);
        if (glide != null) {
          out.write('ਿ');
          i = glide.end;
          final v = _vowels.firstWhere((v) => w.startsWith(v.$1, i));
          out.write(v.$1 == 'a' ? 'ਆ' : v.$3); // "ya" is ਿਆ (pyare, vaseya, kiya)
          i += v.$1.length;
          afterConsonant = false;
          continue;
        }
      }
      final vowel = _vowels.where((v) => w.startsWith(v.$1, i)).firstOrNull;
      if (vowel != null) {
        final end = i + vowel.$1.length == w.length;
        var (_, sign, letter) = vowel;
        // Word-final short vowels are long in romanized Punjabi: tera, chela, sochi.
        if (end && vowel.$1 == 'a') (sign, letter) = ('ਾ', 'ਆ');
        out.write(afterConsonant ? sign : letter);
        afterConsonant = false;
        i += vowel.$1.length;
        continue;
      }
      final cons = _consonants.entries.where((e) => w.startsWith(e.key, i)).fold<MapEntry<String, String>?>(
          null, (best, e) => best == null || e.key.length > best.key.length ? e : best);
      if (cons == null) {
        i++;
        continue;
      }
      out.write(cons.value);
      afterConsonant = true;
      i += cons.key.length;
    }
    return out.toString();
  }
}
