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

  /// True when the Gurmukhi Tukk is shown: Gurmukhi is on, or (Gurmukhi off) this Tukk has
  /// none of the transliterations that are on, so the Tukk is never left empty.
  static bool showsGurmukhi(GurbaniSearchResult v, DisplaySettings s) =>
      s.showGurmukhi ||
      !((s.showHindi && isValid(v.transliterationHi)) || (s.showTransliteration && isValid(v.transliteration)));

  /// What Copy takes from one Tukk: the Gurmukhi when it is shown (as before), else the
  /// transliterations that are shown (Hindi, then English), one per line.
  static String copyText(GurbaniSearchResult v, DisplaySettings? s) {
    if (s == null || showsGurmukhi(v, s)) return v.gurmukhi.trim();
    return [
      if (s.showHindi && isValid(v.transliterationHi)) v.transliterationHi!.trim(),
      if (s.showTransliteration && isValid(v.transliteration)) v.transliteration!.trim(),
    ].join('\n');
  }

  /// Copy text of several Tukks (a Jaap Sahib paragraph): one Tukk per line, or a blank line
  /// between Tukks when each has two texts.
  static String copyTexts(Iterable<GurbaniSearchResult> verses, DisplaySettings? s) {
    final tukks = [for (final v in verses) copyText(v, s)].where((t) => t.isNotEmpty).toList();
    return tukks.join(tukks.any((t) => t.contains('\n')) ? '\n\n' : '\n');
  }

  /// Gurmukhi Tukks only, one per line.
  static String gurmukhiOnly(Iterable<GurbaniSearchResult> verses) =>
      [for (final v in verses) if (v.gurmukhi.trim().isNotEmpty) v.gurmukhi.trim()].join('\n');

  /// Most characters put on the clipboard at once. A Shabad is far below it;
  /// very long Banis would be too big for some phones' clipboards.
  static const clipboardLimit = 50000;

  /// Tukks for the clipboard ([copyText] of each: Gurmukhi, or with Gurmukhi off the visible
  /// transliterations): as many whole Tukks as fit in [limit].
  /// Returns the text, how many Tukks it has, and how many there are in all.
  static ({String text, int copied, int total}) forClipboard(
    Iterable<GurbaniSearchResult> verses, {
    DisplaySettings? settings,
    int limit = clipboardLimit,
  }) {
    final tukks = [for (final v in verses) copyText(v, settings)].where((t) => t.isNotEmpty).toList();
    final separator = tukks.any((t) => t.contains('\n')) ? '\n\n' : '\n';
    final out = <String>[];
    var length = 0;
    for (final t in tukks) {
      final add = t.length + (out.isEmpty ? 0 : separator.length);
      if (length + add > limit) break;
      out.add(t);
      length += add;
    }
    return (text: out.join(separator), copied: out.length, total: tukks.length);
  }
}
