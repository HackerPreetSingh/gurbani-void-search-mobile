/// What the browser's recognizer heard so far in one session.
class WebSpeechHeard {
  const WebSpeechHeard(this.text, this.alternates, {required this.allFinal});

  /// Best guess: every result's first alternative, joined.
  final String text;

  /// Other guesses for the whole text (see [WebSpeechText.combine]).
  final List<String> alternates;

  /// True when the browser marked every result final (no more changes coming).
  final bool allFinal;
}

abstract final class WebSpeechText {
  /// [results]: one entry per Web Speech result (a stretch of speech), each with
  /// the browser's guesses for it, best first. The best text joins every result's
  /// first guess; alternate k uses guess k where a result has one (first guess
  /// elsewhere), so each alternate still covers the whole Tukk.
  /// Empty guesses are skipped (Chrome sometimes sends an empty first guess).
  static WebSpeechHeard combine(List<({bool isFinal, List<String> guesses})> results, {int maxAlternates = 3}) {
    final guesses = [
      for (final r in results) [for (final g in r.guesses) if (g.trim().isNotEmpty) g.trim()],
    ].where((g) => g.isNotEmpty).toList();
    String join(int k) =>
        guesses.map((g) => k < g.length ? g[k] : g.first).join(' ').replaceAll(RegExp(r'\s+'), ' ');
    final text = join(0);
    var most = 0;
    for (final g in guesses) {
      if (g.length > most) most = g.length;
    }
    final alternates = <String>[];
    for (var k = 1; k < most && alternates.length < maxAlternates; k++) {
      final alt = join(k);
      if (alt.isNotEmpty && alt != text && !alternates.contains(alt)) alternates.add(alt);
    }
    return WebSpeechHeard(text, alternates, allFinal: results.isNotEmpty && results.every((r) => r.isFinal));
  }
}
