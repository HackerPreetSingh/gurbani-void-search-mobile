// Pure Dart fuzzy scoring for voice search (second stage: ranks ~200 candidates).
// Design notes: docs/flows/shabad/voice_search_matching.md
import 'dart:math';
import 'dart:typed_data';

abstract final class VoiceScorer {
  static final Int32List _r0 = Int32List(1024), _r1 = Int32List(1024);

  /// Final ranking score: word-by-word alignment + letter-level partial match
  /// + a small bonus for similar length (prefers the exact line over longer ones).
  static double score(String queryKey, List<String> queryWords, String lineKey) {
    final lineWords = lineKey.isEmpty ? const <String>[] : lineKey.split(' ');
    return alignScore(queryWords, lineWords) + 0.5 * semiScore(queryKey, lineKey) + 0.1 * lenRatio(queryKey, lineKey);
  }

  static int levenshtein(String a, String b) {
    final la = a.length, lb = b.length;
    if (la == 0) return lb;
    if (lb == 0) return la;
    if (lb >= _r0.length) return max(la, lb);
    var prev = _r0, cur = _r1;
    for (var j = 0; j <= lb; j++) {
      prev[j] = j;
    }
    for (var i = 1; i <= la; i++) {
      cur[0] = i;
      final ca = a.codeUnitAt(i - 1);
      for (var j = 1; j <= lb; j++) {
        var v = prev[j - 1] + (ca == b.codeUnitAt(j - 1) ? 0 : 1);
        final d = prev[j] + 1;
        if (d < v) v = d;
        final ins = cur[j - 1] + 1;
        if (ins < v) v = ins;
        cur[j] = v;
      }
      final t = prev;
      prev = cur;
      cur = t;
    }
    return prev[lb];
  }

  /// Query must be fully matched; the line's start and end are free (partial lines). 1 = perfect.
  static double semiScore(String q, String l) {
    final m = q.length, n = l.length;
    if (m == 0 || n >= _r0.length) return 0;
    var prev = _r0, cur = _r1;
    for (var j = 0; j <= n; j++) {
      prev[j] = 0;
    }
    for (var i = 1; i <= m; i++) {
      cur[0] = i;
      final cq = q.codeUnitAt(i - 1);
      for (var j = 1; j <= n; j++) {
        var v = prev[j - 1] + (cq == l.codeUnitAt(j - 1) ? 0 : 1);
        final d = prev[j] + 1;
        if (d < v) v = d;
        final ins = cur[j - 1] + 1;
        if (ins < v) v = ins;
        cur[j] = v;
      }
      final t = prev;
      prev = cur;
      cur = t;
    }
    var best = m;
    for (var j = 0; j <= n; j++) {
      if (prev[j] < best) best = prev[j];
    }
    return 1 - best / m;
  }

  static double _wordSim(String a, String b) {
    final m = max(a.length, b.length);
    return m == 0 ? 1 : 1 - levenshtein(a, b) / m;
  }

  static double _match(String a, String b) => 2 * _wordSim(a, b) - 1; // exact 1, unrelated -1

  /// In-order word alignment: free leading/trailing line words, penalties for
  /// missed/extra words, and transitions for merged/split words (ਬਰਮੋਹਿ = ਬਰੁ ਮੋਹਿ).
  static double alignScore(List<String> q, List<String> l) {
    const gapQ = -0.5, gapL = -0.3, mergePen = 0.1;
    final m = q.length, n = l.length;
    if (m == 0 || n == 0) return 0;
    final w = n + 1;
    final s = Float64List((m + 1) * w);
    for (var i = 1; i <= m; i++) {
      s[i * w] = s[(i - 1) * w] + gapQ;
      for (var j = 1; j <= n; j++) {
        var v = s[(i - 1) * w + j - 1] + _match(q[i - 1], l[j - 1]);
        final a = s[(i - 1) * w + j] + gapQ;
        if (a > v) v = a;
        final b = s[i * w + j - 1] + gapL;
        if (b > v) v = b;
        if (j >= 2) {
          final c = s[(i - 1) * w + j - 2] + _match(q[i - 1], l[j - 2] + l[j - 1]) - mergePen;
          if (c > v) v = c;
        }
        if (i >= 2) {
          final d = s[(i - 2) * w + j - 1] + _match(q[i - 2] + q[i - 1], l[j - 1]) - mergePen;
          if (d > v) v = d;
        }
        s[i * w + j] = v;
      }
    }
    var best = double.negativeInfinity;
    for (var j = 0; j <= n; j++) {
      if (s[m * w + j] > best) best = s[m * w + j];
    }
    return best / m;
  }

  static double lenRatio(String q, String l) {
    final a = q.length, b = l.length;
    return a == 0 || b == 0 ? 0 : min(a, b) / max(a, b);
  }
}
