// Read-only analysis (not part of the app): can the Vishram positions of a Gurmukhi Tukk
// be used for its Hindi transliteration? Vishrams (`visraams` JSON, BaniDB) mark a word
// index in the Gurmukhi Tukk, so this works only when both have the same number of words.
//
//   dart run bin/check_hindi_vishram.dart [db.sqlite ...]
//
// Default: both databases in assets/database/. Prints counts and typical mismatches.
import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

List<String> _words(String s) => s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

void main(List<String> args) {
  final paths = args.isNotEmpty
      ? args
      : ['assets/database/shabads_offline.sqlite', 'assets/database/nitnem_offline.sqlite'];
  for (final path in paths) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    final rows = db.select('SELECT id, gurmukhi, transliteration_hi, visraams FROM verses');
    var total = 0, withHindi = 0, withVishram = 0, both = 0, same = 0, sameInRange = 0;
    final diffCounts = <int, int>{};
    final reasons = <String, int>{};
    final examples = <String, List<String>>{};

    for (final r in rows) {
      total++;
      final g = (r['gurmukhi'] as String?) ?? '';
      final h = r['transliteration_hi'] as String?;
      final v = r['visraams'] as String?;
      final hasHindi = h != null && h.trim().isNotEmpty && !h.toLowerCase().contains('null');
      List<dynamic> vs = const [];
      if (v != null && v.isNotEmpty && v != '[]') {
        try {
          vs = jsonDecode(v) as List<dynamic>;
        } catch (_) {}
      }
      if (hasHindi) withHindi++;
      if (vs.isNotEmpty) withVishram++;
      if (!hasHindi || vs.isEmpty) continue;
      both++;
      final gw = _words(g), hw = _words(h);
      if (gw.length == hw.length) {
        same++;
        final maxP = vs.map((e) => int.tryParse('${e['p']}') ?? -1).reduce((a, b) => a > b ? a : b);
        if (maxP < hw.length) sameInRange++;
        continue;
      }
      final d = hw.length - gw.length;
      diffCounts[d] = (diffCounts[d] ?? 0) + 1;
      final String reason;
      if (g.contains('ੴ')) {
        reason = 'Gurmukhi has ੴ';
      } else if (d > 0) {
        reason = 'Hindi has more words (split words)';
      } else {
        reason = 'Hindi has fewer words (joined words)';
      }
      reasons[reason] = (reasons[reason] ?? 0) + 1;
      final ex = examples.putIfAbsent(reason, () => []);
      if (ex.length < 6) ex.add('  id ${r['id']}: ${gw.length} / ${hw.length} words\n    $g\n    $h');
    }
    db.close();

    String pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(2)}%';
    print('== $path');
    print('Tukks: $total, with Hindi transliteration: $withHindi, with Vishrams: $withVishram');
    print('With both: $both');
    print('  same number of words: $same (${pct(same, both)}), Vishram positions in range: $sameInRange');
    print('  different: ${both - same} (${pct(both - same, both)})');
    print('  word difference (Hindi - Gurmukhi): ${(diffCounts.entries.toList()..sort((a, b) => b.value - a.value)).map((e) => '${e.key > 0 ? '+' : ''}${e.key}: ${e.value}').join(', ')}');
    for (final e in reasons.entries) {
      print('  ${e.key}: ${e.value}');
      examples[e.key]!.forEach(print);
    }
    print('');
  }
}
