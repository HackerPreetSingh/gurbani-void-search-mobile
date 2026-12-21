import '../../domain/models/gurbani_search_result.dart';
import '../../../settings/domain/models/display_settings.dart';

/// Texts of a Tukk: which meanings are shown (used by [GurbaniVerseView]) and
/// the Gurmukhi text that Copy puts on the clipboard.
abstract final class VerseText {
  static bool isValid(String? s) {
    if (s == null) return false;
    final t = s.trim();
    return t.isNotEmpty && !t.toLowerCase().contains('null');
  }

  /// The Punjabi teeka chosen in settings (with fallbacks), or null.
  static String? punjabiMeaning(GurbaniSearchResult v, DisplaySettings s) {
    final text = switch (s.punjabiTeekaSource) {
      PunjabiTeekaSource.ft => v.translationPaFt ?? v.translationPaSs ?? v.translationPa,
      PunjabiTeekaSource.ms => v.translationPaMs ?? v.translationPaSs ?? v.translationPa,
      _ => v.translationPaSs ?? v.translationPa,
    };
    return isValid(text) ? text : null;
  }

  /// The English translation chosen in settings (with fallbacks), or null.
  static String? englishMeaning(GurbaniSearchResult v, DisplaySettings s) {
    final text = s.englishTranslationSource == EnglishTranslationSource.ms
        ? v.translationEnMs ?? v.translationEnBdb ?? v.translation
        : v.translationEnBdb ?? v.translation;
    return isValid(text) ? text : null;
  }

  /// Gurmukhi Tukks only, one per line.
  static String gurmukhiOnly(Iterable<GurbaniSearchResult> verses) =>
      [for (final v in verses) if (v.gurmukhi.trim().isNotEmpty) v.gurmukhi.trim()].join('\n');

  /// Most characters put on the clipboard at once. A Shabad is far below it;
  /// very long Banis would be too big for some phones' clipboards.
  static const clipboardLimit = 50000;

  /// Gurmukhi Tukks for the clipboard: as many whole Tukks as fit in [limit].
  /// Returns the text, how many Tukks it has, and how many there are in all.
  static ({String text, int copied, int total}) gurmukhiForClipboard(
    Iterable<GurbaniSearchResult> verses, {
    int limit = clipboardLimit,
  }) {
    final tukks = [for (final v in verses) if (v.gurmukhi.trim().isNotEmpty) v.gurmukhi.trim()];
    final out = <String>[];
    var length = 0;
    for (final t in tukks) {
      final add = t.length + (out.isEmpty ? 0 : 1);
      if (length + add > limit) break;
      out.add(t);
      length += add;
    }
    return (text: out.join('\n'), copied: out.length, total: tukks.length);
  }
}
