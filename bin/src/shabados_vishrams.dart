// Vishrams from the Shabad OS database, in our `visraams` format.
//
// Shabad OS writes the pauses into the Gurmukhi text itself, right after a word:
// ';' = main Vishram, ',' or '.' = short pause (Yamki), except that in a Tukk without
// ';' its ',' IS the main Vishram (BaniDB marks it so in 106 of 109 Sri Guru Granth
// Sahib Ji Tukks and 48 of 50 Dasam Tukks where both have marks; checked 2026-12-30).
// Ours (BaniDB's format) is JSON with the word index: [{"p": 3, "t": "y"}, {"p": 6, "t": "v"}].
// Example: "ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ, ਸੋ ਘਰੁ ਕੇਹਾ; ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮਾਲੇ ॥"
//          → [{"p":3,"t":"y"},{"p":6,"t":"v"}] (same as BaniDB for this Tukk).

/// Pause marks Shabad OS puts after a word.
final _marks = RegExp(r'[;,.]');

/// A word that is only dandas / numbers ("॥", "॥੧॥", "।੧੫।").
final _dandaOnly = RegExp(r'^[।॥੦-੯]+$');

/// Words of a Tukk the way the app counts them (vishram_service.dart): split at spaces.
List<String> words(String text) => text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

/// Vowel signs and other marks on letters (sihari, aunkar, bindi, tippi, addak,
/// halant, nukta, pairin haaraa …): the Nitnem Gutka and the Das Granthi often spell
/// the same word differently with these ("ਉਬਾਰਿ" / "ਉਬਾਰ", "ਚੱਤੁ੍ਰ" / "ਚਤ੍ਰੁ").
final _letterMarks = RegExp('[\u0A01-\u0A03\u0A3C\u0A3E-\u0A4D\u0A51\u0A70\u0A71\u0A75]');

/// A word reduced to its letters: no pause marks, dandas or vowel signs. Two Tukks
/// whose words have the same letters, in the same order, are the same Tukk.
String _bare(String w) => w.replaceAll(_marks, '').replaceAll(RegExp(r'[।॥੦-੯]'), '').replaceAll(_letterMarks, '');

/// Indexes (in [ws]) of the real words, leaving out danda-only words like "॥੧॥".
List<int> _wordIndexes(List<String> ws) => [
  for (final (i, w) in ws.indexed)
    if (!_dandaOnly.hasMatch(w.replaceAll(_marks, ''))) i,
];

/// The letters of a Tukk's words (see [_bare]): what both databases must share.
String matchKey(String text) {
  final ws = words(text);
  return [for (final i in _wordIndexes(ws)) _bare(ws[i])].where((w) => w.isNotEmpty).join(' ');
}

/// The pauses of a Shabad OS Tukk as (n-th real word, 'v' | 'y'), or empty when it has none.
List<({int n, String t})> pausesOf(String shabadOsText) {
  final ws = words(shabadOsText);
  // No ';' in the Tukk: its ',' is the main Vishram, not a short pause.
  final comma = shabadOsText.contains(';') ? 'y' : 'v';
  return [
    for (final (n, i) in _wordIndexes(ws).indexed)
      if (ws[i].contains(';'))
        (n: n, t: 'v')
      else if (ws[i].contains(','))
        (n: n, t: comma)
      else if (ws[i].contains('.'))
        (n: n, t: 'y'),
  ];
}

/// The pauses of [shabadOsText] placed on our Tukk [ours]: JSON for the `visraams`
/// column, or null when there are none or the words differ (then the Tukk keeps no
/// Vishrams rather than wrong ones).
String? visraamsFor(String ours, String shabadOsText) {
  final pauses = pausesOf(shabadOsText);
  if (pauses.isEmpty || matchKey(ours) != matchKey(shabadOsText)) return null;
  final ourWords = words(ours);
  final ourIndexes = _wordIndexes(ourWords);
  final theirWords = words(shabadOsText);
  final theirIndexes = _wordIndexes(theirWords);
  if (ourIndexes.length != theirIndexes.length) return null;
  final out = <String>[];
  for (final pause in pauses) {
    if (_bare(ourWords[ourIndexes[pause.n]]) != _bare(theirWords[theirIndexes[pause.n]])) return null;
    out.add('{"p":${ourIndexes[pause.n]},"t":"${pause.t}"}');
  }
  return '[${out.join(',')}]';
}

/// True when a `visraams` value has no pauses (null, empty or an empty list).
bool hasNoVishrams(String? visraams) {
  final v = visraams?.trim() ?? '';
  return v.isEmpty || v == '[]' || v == '{}' || v == 'null';
}
