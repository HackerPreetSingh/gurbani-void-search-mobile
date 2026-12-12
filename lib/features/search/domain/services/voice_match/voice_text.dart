// Pure Dart (no Flutter imports): shared by the app and bin/build_voice_index.dart,
// so the precomputed index and the live query are always cleaned the same way.
// Design notes: docs/flows/shabad/voice_search_matching.md

/// Light "fold" of Gurmukhi text for voice matching.
///
/// Keeps every vowel sign except the silent word-final lagaan, and only merges
/// spellings that sound the same or that speech recognizers write differently
/// from Gurbani orthography (ਸ਼/ਸ, ਣ/ਨ, ਂ/ੰ/ੱ, ੀ/ਿ, ੂ/ੁ, half letters).
abstract final class VoiceText {
  /// Bump when [foldWord] or [trigramCodes] change; the index must then be rebuilt.
  static const int version = 1;

  static const Set<int> _drop = {
    0x0A3C, // nukta
    0x0A71, // addhak
    0x0A70, // tippi
    0x0A02, // bindi
    0x0A01, // adak bindi
    0x0A4D, // virama (pairin)
    0x0A51, // udaat
    0x0A75, // yakash
  };

  static const Map<int, int> _map = {
    0x0A36: 0x0A38, // ਸ਼ -> ਸ
    0x0A59: 0x0A16, // ਖ਼ -> ਖ
    0x0A5A: 0x0A17, // ਗ਼ -> ਗ
    0x0A5B: 0x0A1C, // ਜ਼ -> ਜ
    0x0A5E: 0x0A2B, // ਫ਼ -> ਫ
    0x0A33: 0x0A32, // ਲ਼ -> ਲ
    0x0A23: 0x0A28, // ਣ -> ਨ
    0x0A40: 0x0A3F, // ੀ -> ਿ
    0x0A42: 0x0A41, // ੂ -> ੁ
    0x0A08: 0x0A07, // ਈ -> ਇ
    0x0A0A: 0x0A09, // ਊ -> ਉ
  };

  static final RegExp _spaces = RegExp(r'\s+');

  static bool _isGurmukhiLetter(int r) => r >= 0x0A00 && r <= 0x0A7F && !(r >= 0x0A66 && r <= 0x0A6F);

  static String foldWord(String word) {
    final src = word.runes.where(_isGurmukhiLetter).toList();
    // Silent word-final lagaan (ੁ / ਿ): not pronounced, usually not written by recognizers.
    final significant = src.where((r) => !_drop.contains(r)).toList();
    if (significant.length > 2 && (significant.last == 0x0A41 || significant.last == 0x0A3F)) {
      src.removeAt(src.lastIndexOf(significant.last));
    }
    final out = <int>[];
    for (final r in src) {
      if (_drop.contains(r)) continue;
      out.add(_map[r] ?? r);
    }
    return String.fromCharCodes(out);
  }

  static List<String> foldWords(String text) =>
      text.split(_spaces).map(foldWord).where((w) => w.isNotEmpty).toList();

  /// The value stored in `verses.voice_key`.
  static String fold(String text) => foldWords(text).join(' ');

  // ── 3-letter chunks (trigrams) ──
  static const int _base = 129; // 0 = space, 1..128 = Gurmukhi block offset

  static int _enc(int codeUnit) => codeUnit == 32 ? 0 : (codeUnit - 0x0A00 + 1).clamp(1, 128);

  /// Distinct trigram codes of a folded key (padded with spaces at both ends).
  static List<int> trigramCodes(String foldedKey) {
    final s = ' $foldedKey ';
    final set = <int>{};
    for (var i = 0; i + 2 < s.length; i++) {
      set.add(_enc(s.codeUnitAt(i)) * _base * _base + _enc(s.codeUnitAt(i + 1)) * _base + _enc(s.codeUnitAt(i + 2)));
    }
    return set.toList();
  }
}
