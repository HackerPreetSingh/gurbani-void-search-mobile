/// Letter-by-letter Devanagari → Gurmukhi conversion.
///
/// Apple's speech recognizer (iOS/macOS) has no Punjabi model, so on those
/// platforms voice search listens in Hindi and converts the Devanagari
/// transcript to Gurmukhi. The two Unicode blocks are laid out in parallel
/// (Gurmukhi = Devanagari + 0x100), so most characters map directly; the few
/// letters Gurmukhi lacks are mapped to their nearest Gurmukhi sound.
abstract final class DevanagariToGurmukhi {
  static const int _offset = 0x100;

  /// Devanagari characters with no direct Gurmukhi counterpart.
  static const Map<int, String> _special = {
    0x090B: 'ਰਿ', // ऋ
    0x090D: 'ਏ', // ऍ
    0x090E: 'ਏ', // ऎ
    0x0911: 'ਔ', // ऑ
    0x0912: 'ਓ', // ऒ
    0x0929: 'ਨ', // ऩ
    0x0931: 'ਰ', // ऱ
    0x0934: 'ਲ਼', // ऴ
    0x0937: 'ਸ਼', // ष
    0x0943: '੍ਰਿ', // ृ
    0x0945: 'ੇ', // ॅ
    0x0946: 'ੇ', // ॆ
    0x0949: 'ੌ', // ॉ
    0x094A: 'ੋ', // ॊ
    0x0950: 'ੴ', // ॐ
    0x0958: 'ਕ', // क़
    0x095D: 'ੜ', // ढ़
    0x095F: 'ਯ', // य़
    0x0964: '।', // danda (shared)
    0x0965: '॥', // double danda (shared)
  };

  static bool containsDevanagari(String text) =>
      text.runes.any((r) => r >= 0x0900 && r <= 0x097F);

  static String convert(String text) {
    if (!containsDevanagari(text)) return text;
    final out = StringBuffer();
    for (final r in text.runes) {
      if (r < 0x0900 || r > 0x097F) {
        out.writeCharCode(r);
        continue;
      }
      final special = _special[r];
      if (special != null) {
        out.write(special);
        continue;
      }
      final g = r + _offset;
      if (_isAssignedGurmukhi(g)) out.writeCharCode(g);
      // Anything else (rare Vedic marks etc.) is dropped.
    }
    return out.toString();
  }

  static bool _isAssignedGurmukhi(int c) =>
      (c >= 0x0A01 && c <= 0x0A03) ||
      (c >= 0x0A05 && c <= 0x0A0A) ||
      (c >= 0x0A0F && c <= 0x0A10) ||
      (c >= 0x0A13 && c <= 0x0A28) ||
      (c >= 0x0A2A && c <= 0x0A30) ||
      (c >= 0x0A32 && c <= 0x0A33) ||
      (c >= 0x0A35 && c <= 0x0A36) ||
      (c >= 0x0A38 && c <= 0x0A39) ||
      c == 0x0A3C ||
      (c >= 0x0A3E && c <= 0x0A42) ||
      (c >= 0x0A47 && c <= 0x0A48) ||
      (c >= 0x0A4B && c <= 0x0A4D) ||
      c == 0x0A51 ||
      (c >= 0x0A59 && c <= 0x0A5C) ||
      c == 0x0A5E ||
      (c >= 0x0A66 && c <= 0x0A76);
}
