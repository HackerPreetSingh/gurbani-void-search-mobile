import '../../domain/models/gurbani_search_result.dart';
import '../../../settings/domain/models/display_settings.dart';

/// Which texts of a line are shown with the current display settings. Used by
/// [GurbaniVerseView] (what is drawn) and by Copy / Share (what is copied), so
/// both always match.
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

  /// Every text shown for [v], in screen order: Gurmukhi first, then the
  /// transliterations and meanings that are switched on.
  static List<String> shown(GurbaniSearchResult v, DisplaySettings s) => [
        v.gurmukhi.trim(),
        if (s.showHindi && isValid(v.transliterationHi)) v.transliterationHi!.trim(),
        if (s.showTransliteration && isValid(v.transliteration)) v.transliteration!.trim(),
        if (s.showUrduTransliteration && isValid(v.transliterationUr)) v.transliterationUr!.trim(),
        if (s.showPunjabiMeaning) ?punjabiMeaning(v, s)?.trim(),
        if (s.showEnglishMeaning) ?englishMeaning(v, s)?.trim(),
        if (s.showSpanish && isValid(v.translationEs)) v.translationEs!.trim(),
        if (s.showHindiMeaning && isValid(v.translationHi)) v.translationHi!.trim(),
      ];

  /// Gurmukhi lines only, one per line.
  static String gurmukhiOnly(Iterable<GurbaniSearchResult> verses) =>
      [for (final v in verses) if (v.gurmukhi.trim().isNotEmpty) v.gurmukhi.trim()].join('\n');

  /// Everything shown, a blank line between verses.
  static String everythingShown(Iterable<GurbaniSearchResult> verses, DisplaySettings s) =>
      [for (final v in verses) shown(v, s).join('\n')].join('\n\n');
}
