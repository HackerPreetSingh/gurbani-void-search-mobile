import '../../domain/models/bani.dart';

/// One Pauri / stanza / Shabad of a Bani: [index] = its first row in the verse list.
class BaniStanza {
  const BaniStanza({required this.index, required this.firstLine, this.number});
  final int index;
  final String firstLine;

  /// The stanza's own number, from the ॥N॥ at the end of its last line (Gurmukhi digits).
  final String? number;
}

/// A titled part of a Bani (ਅਸਟਪਦੀ ੩, ਪਉੜੀ ੫, ਸਲੋਕੁ, a Raag heading…) and its stanzas.
/// [title] is null for stanzas that come before any heading.
class BaniSection {
  const BaniSection({required this.index, required this.title, required this.stanzas});
  final int index;
  final String? title;
  final List<BaniStanza> stanzas;
}

/// Builds the "Jump to" list of a Bani from the Nitnem DB columns:
/// * `header` 2 = a section heading (header 1 = the Mangal, which starts the next part);
/// * `paragraph` = BaniDB's grouping of lines into Pauris / stanzas.
///
/// Clean-ups so the list reads like the Bani:
/// * a heading with no stanza of its own (e.g. ਗਉੜੀ ਸੁਖਮਨੀ ਮਃ ੫) joins the next part;
/// * a repeated heading with one stanza that leads into another repeated heading joins
///   it (Sukhmani: ਸਲੋਕੁ + ਅਸਟਪਦੀ = one Ashtapadi; Vaars: Saloks + ਪਉੜੀ = one Pauri);
/// * titles repeated 5+ times are numbered (ਅਸਟਪਦੀ ੧ … ੨੪, ਪਉੜੀ ੧ …);
/// * Asa di Vaar is listed by its 24 Chhants (see below).
///
/// [verses] must be the list the screen shows (after the Maryada filter), so the
/// indexes match its rows.
List<BaniSection> buildBaniOutline(List<BaniVerse> verses) {
  final raw = <_RawSection>[];
  _RawSection? current;
  int? pendingStart; // first header row not yet given to a section/stanza
  var i = 0;
  while (i < verses.length) {
    final v = verses[i];
    if (v.header > 0) {
      pendingStart ??= i;
      if (v.header == 2) {
        current = _RawSection(pendingStart, _clean(v.verse.gurmukhi));
        raw.add(current);
        pendingStart = null;
      }
      i++;
      continue;
    }
    // A stanza = the rows of one paragraph, also ended by a line closing with ॥N॥
    // (BaniDB's paragraphs hold whole Chhand blocks in Jaap Sahib).
    var j = i;
    final p = v.paragraph;
    while (p != null &&
        j + 1 < verses.length &&
        verses[j + 1].header == 0 &&
        verses[j + 1].paragraph == p &&
        !_stanzaEnd.hasMatch(verses[j].verse.gurmukhi)) {
      j++;
    }
    final start = pendingStart ?? i;
    pendingStart = null;
    if (current == null) {
      current = _RawSection(start, null);
      raw.add(current);
    }
    current.stanzas.add(BaniStanza(
      index: start,
      firstLine: _clean(v.verse.gurmukhi),
      number: _number.firstMatch(verses[j].verse.gurmukhi)?.group(1),
    ));
    i = j + 1;
  }

  // Asa di Vaar: BaniDB marks each Chhant (Chhakka) sung between the Pauris with a
  // ❁ row. Then the list is the 24 Chhants (Chant 1 = from the start, Chant N = after
  // the (N-1)th ❁; the last ❁ closes the Bani), each with its Saloks and Pauri.
  final markers = [
    for (var k = 0; k < verses.length; k++)
      if (verses[k].header > 0 && verses[k].verse.gurmukhi.trim() == '❁') k,
  ];
  if (markers.length >= 5) {
    final stanzas = [for (final s in raw) ...s.stanzas];
    final starts = [0, ...markers.where((m) => stanzas.any((s) => s.index >= m))];
    return [
      for (var k = 0; k < starts.length; k++)
        BaniSection(
          index: starts[k],
          title: 'Chant ${k + 1}',
          stanzas: stanzas
              .where((s) => s.index >= starts[k] && (k + 1 == starts.length || s.index < starts[k + 1]))
              .toList(),
        ),
    ];
  }

  final counts = <String?, int>{};
  for (final s in raw) {
    counts[s.title] = (counts[s.title] ?? 0) + 1;
  }
  bool repeated(String? title) => title != null && (counts[title] ?? 0) > 1;

  final merged = <_RawSection>[];
  _RawSection? carry;
  for (var k = 0; k < raw.length; k++) {
    final s = raw[k];
    final next = k + 1 < raw.length ? raw[k + 1] : null;
    final own = s.stanzas.length;
    final section = carry == null ? s : (_RawSection(carry.index, s.title)..stanzas.addAll([...carry.stanzas, ...s.stanzas]));
    carry = null;
    final leadsIn = next != null &&
        (own == 0 || (own == 1 && repeated(s.title) && repeated(next.title) && next.title != s.title));
    if (leadsIn) {
      carry = section;
    } else {
      merged.add(section);
    }
  }
  if (carry != null) merged.add(carry);

  final total = <String?, int>{};
  for (final s in merged) {
    total[s.title] = (total[s.title] ?? 0) + 1;
  }
  final seen = <String?, int>{};
  return [
    for (final s in merged)
      BaniSection(
        index: s.index,
        title: s.title == null || (total[s.title] ?? 0) < 5
            ? s.title
            : '${s.title} ${_gurmukhiDigits((seen[s.title] = (seen[s.title] ?? 0) + 1))}',
        stanzas: s.stanzas,
      ),
  ];
}

class _RawSection {
  _RawSection(this.index, this.title);
  final int index;
  final String? title;
  final stanzas = <BaniStanza>[];
}

final _number = RegExp(r'॥\s*([੦-੯]+)\s*॥');
final _stanzaEnd = RegExp(r'॥\s*[੦-੯]+\s*॥(\s*[੦-੯]+\s*॥)*\s*$');

/// Drops the ॥੧॥ numbers and the ॥ marks: "॥ ਜਪੁ ॥" -> "ਜਪੁ", "…ਨਾਲਿ ॥੧॥" -> "…ਨਾਲਿ".
String _clean(String gurmukhi) => gurmukhi
    .replaceAll(RegExp(r'॥\s*[੦-੯]+\s*(?=॥)'), '')
    .replaceAll('॥', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _gurmukhiDigits(int n) => n.toString().split('').map((d) => '੦੧੨੩੪੫੬੭੮੯'[int.parse(d)]).join();
