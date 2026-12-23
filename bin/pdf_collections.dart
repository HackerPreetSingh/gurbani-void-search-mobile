// Finds the Gurbani in a Kirtan "dharna copy" PDF and matches every quote (pramaan) with
// the database, so Collections can be made from it. Nothing is changed in the app data: it
// only writes a review report.
//
//   swift tool/pdf_collections/extract.swift <in.pdf> temp/review/<name>.txt
//   dart run bin/pdf_collections.dart temp/review/<name>.txt temp/review/<name> [--clean] [--from-page N]
//
//   --clean        the PDF does not draw its text several times (no repeat clean-up needed)
//   --from-page N  skip the pages before N (index pages), default 2
//   --starts 2,6,15,...  first page of each topic (from the PDF's index); without it a new
//                  topic starts where the quote numbers start again at 1
//
// The PDFs use old ASCII Gurmukhi fonts (GurbaniAkhar style); the text is converted to
// Gurmukhi, split into topics (title + numbered quotes) and every quote is compared with
// assets/database/shabads_offline.sqlite. Strict rules:
//   A  sure:       the whole quote is made of complete Tukks of ONE Shabad (exact match)
//   B  extra text: complete Tukks of one Shabad plus text before/after that is not Gurbani
//                  in the DB (often an unlabelled dharna) -> listed, not included
//   C  doubt:      partly matching, more than one possible Shabad, ... -> listed
//   D  no match:   nothing of it found in the DB (dharna / poem) -> listed, not included
// Output: <outDir>/report.md (for review) and <outDir>/matches.json (A + details).
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

const _shabadsDb = 'assets/database/shabads_offline.sqlite';
const _minContent = 15; // a quote needs at least this many matched letters (no headings)

// ---------------------------------------------------------------- ASCII font -> Gurmukhi
const _letters = {
  'a': 'ੳ', 'A': 'ਅ', 'e': 'ੲ', 's': 'ਸ', 'h': 'ਹ', 'k': 'ਕ', 'K': 'ਖ', 'g': 'ਗ', 'G': 'ਘ',
  '|': 'ਙ', 'c': 'ਚ', 'C': 'ਛ', 'j': 'ਜ', 'J': 'ਝ', '\\': 'ਞ', 't': 'ਟ', 'T': 'ਠ', 'f': 'ਡ',
  'F': 'ਢ', 'x': 'ਣ', 'q': 'ਤ', 'Q': 'ਥ', 'd': 'ਦ', 'D': 'ਧ', 'n': 'ਨ', 'p': 'ਪ', 'P': 'ਫ',
  'b': 'ਬ', 'B': 'ਭ', 'm': 'ਮ', 'X': 'ਯ', 'r': 'ਰ', 'l': 'ਲ', 'v': 'ਵ', 'V': 'ੜ', 'S': 'ਸ਼',
  '^': 'ਖ਼', 'Z': 'ਗ਼', 'z': 'ਜ਼', '&': 'ਫ਼', 'L': 'ਲ਼', 'E': 'ਓ', '<': 'ੴ', 'ƒ': 'ਨੂੰ',
};
const _marks = {
  'w': 'ਾ', 'W': 'ਾਂ', 'I': 'ੀ', 'u': 'ੁ', 'U': 'ੂ', 'y': 'ੇ', 'Y': 'ੈ', 'o': 'ੋ', 'O': 'ੌ',
  'M': 'ੰ', 'µ': 'ੰ', 'N': 'ਂ', 'ˆ': 'ਂ', '`': 'ੱ', '~': 'ੱ', 'H': '੍ਹ', '@': '੍ਹ', 'R': '੍ਰ',
  '®': '੍ਰ', 'Í': '੍ਵ', '˜': '੍ਨ', 'œ': '੍ਤ', '†': '੍ਟ', 'ç': '੍ਚ', 'Î': '੍ਯ', '´': 'ੵ',
  'Ï': 'ੵ', 'ü': 'ੁ', '¨': 'ੂ', 'Ú': 'ਃ', 'æ': '਼',
};
const _other = {
  ']': '॥', '[': '।', 'Ø': '', '>': '', '…': ' ', '0': '੦', '1': '੧', '2': '੨', '3': '੩',
  '4': '੪', '5': '੫', '6': '੬', '7': '੭', '8': '੮', '9': '੯',
};

final _unknown = <String, int>{};

/// ASCII font text -> Unicode Gurmukhi. Sihari ('i') is typed before its letter in these
/// fonts; in Unicode it comes after the letter (and after a subjoined ੍ਰ etc.).
String toGurmukhi(String ascii) {
  final s = ascii.replaceAll('Ã¼', 'ü'); // one PDF has this one character double-encoded
  final out = StringBuffer();
  var sihari = false;
  final chars = s.split('');
  for (var i = 0; i < chars.length; i++) {
    final c = chars[i];
    if (c == 'i') {
      sihari = true;
      continue;
    }
    final letter = _letters[c];
    if (letter != null) {
      out.write(letter);
      if (sihari) {
        // write the sihari after the subjoined letters / nukta that belong to this letter
        while (i + 1 < chars.length && const {'R', '®', 'H', '@', 'Í', '˜', 'œ', '†', 'ç', 'Î', '´', 'Ï', 'æ'}.contains(chars[i + 1])) {
          out.write(_marks[chars[++i]]);
        }
        out.write('ਿ');
        sihari = false;
      }
      continue;
    }
    final mark = _marks[c] ?? _other[c];
    if (mark != null) {
      out.write(mark);
    } else if (RegExp(r'[\s,.;:!?()\-—=\x27"/]').hasMatch(c)) {
      out.write(c);
    } else {
      _unknown[c] = (_unknown[c] ?? 0) + 1;
      out.write(c);
    }
  }
  return out.toString();
}

// ---------------------------------------------------------------- comparison key
const _decompose = {
  'ਆ': 'ਅਾ', 'ਇ': 'ੲਿ', 'ਈ': 'ੲੀ', 'ਉ': 'ੳੁ', 'ਊ': 'ੳੂ', 'ਏ': 'ੲੇ', 'ਐ': 'ਅੈ', 'ਓ': 'ੳੋ',
  'ਔ': 'ਅੌ', 'ਸ਼': 'ਸ', 'ਖ਼': 'ਖ', 'ਗ਼': 'ਗ', 'ਜ਼': 'ਜ', 'ਫ਼': 'ਫ', 'ਲ਼': 'ਲ', 'ਂ': 'ੰ',
  '਼': '', 'ੱ': '',
};

int _rank(String unit) {
  if (unit.startsWith('੍')) return 0;
  if (unit == 'ੵ') return 1;
  if (unit == 'ੰ') return 3;
  if (unit == 'ਃ') return 4;
  return 2; // vowel signs
}

bool _isMark(int cu) => (cu >= 0x0A3C && cu <= 0x0A4D) || cu == 0x0A70 || cu == 0x0A71 || cu == 0x0A75 || cu == 0x0A01 || cu == 0x0A02 || cu == 0x0A03 || cu == 0x0A51;

/// Gurmukhi -> comparison key: letters and vowel signs only (no spaces, ॥, numbers, ਰਹਾਉ),
/// same spelling for the same sounds (ਆ = ਅ+ਾ, bindi = tippi, no addak / nukta), and the
/// signs of each letter in a fixed order. Only used to compare, never shown.
String keyOf(String gurmukhi) {
  final b = StringBuffer();
  for (final r in gurmukhi.runes) {
    final c = String.fromCharCode(r);
    if ((r >= 0x0A01 && r <= 0x0A75) && !(r >= 0x0A66 && r <= 0x0A6F)) b.write(_decompose[c] ?? c);
  }
  final flat = b.toString().replaceAll('ਰਹਾੳੁ', ''); // ਰਹਾਉ
  // sort the signs inside each letter cluster
  final out = StringBuffer();
  final units = flat.split('');
  var i = 0;
  while (i < units.length) {
    out.write(units[i++]);
    final marks = <String>[];
    while (i < units.length && _isMark(units[i].codeUnitAt(0))) {
      if (units[i] == '੍' && i + 1 < units.length) {
        marks.add('੍${units[i + 1]}');
        i += 2;
      } else {
        marks.add(units[i++]);
      }
    }
    marks.sort((a, b) => _rank(a).compareTo(_rank(b)));
    String? last;
    for (final m in marks) {
      if (m != last) out.write(m);
      last = m;
    }
  }
  return out.toString();
}

// ---------------------------------------------------------------- repeated text clean-up
// Copies made by the bold effect: long pieces (10+ letters) repeated with at most a space in
// between, or short pieces glued together ("ਵਾਈ॥ਵਾਈ॥ਵਾਈ॥"). Real repeats in Gurbani ("ਹਰਿ ਹਰਿ",
// "ਬਿਸਮ ਬਿਸਮ ਬਿਸਮ") are short and separated by spaces, so they stay.
final _repLong = RegExp(r'(\S.{8,298}?\S)(?:\s?\1){1,3}', dotAll: true);
final _repShort = RegExp(r'(\S.{0,2}?\S)\1{2,}|(\S.{2,7}?\S)\2+', dotAll: true);
final _char3 = RegExp(r'(\S)\1{2,}');

/// These PDFs often draw each piece of text 2-4 times; the text extraction then repeats it
/// ("ਅੰਮ੍ਰਿਤ ਬਾਣੀਅੰਮ੍ਰਿਤ ਬਾਣੀ..."). Keep one copy (careful version: keeps real repeats).
String collapse(String s) {
  var t = s.replaceAllMapped(_char3, (m) => m[1]!);
  for (var round = 0; round < 2; round++) {
    t = t.replaceAllMapped(_repLong, (m) => m[1]!);
    t = t.replaceAllMapped(_repShort, (m) => m[1] ?? m[2]!);
  }
  return t;
}

final _strong3 = RegExp(r'(.{2,60}?)(?:\s*\1){2,}', dotAll: true);
final _strong2 = RegExp(r'(.{4,250}?)\s*\1', dotAll: true);

/// Strong version: also removes copies separated by spaces, but then also shortens real
/// repeats ("ਹਰਿ ਹਰਿ" -> "ਹਰਿ"). Each quote is matched both ways and the better result is kept;
/// only exact matches of complete DB Tukks count either way.
String collapseStrong(String s) {
  var t = s;
  for (var round = 0; round < 2; round++) {
    t = t.replaceAllMapped(_char3, (m) => m[1]!);
    t = t.replaceAllMapped(_strong3, (m) => m[1]!);
    t = t.replaceAllMapped(_strong2, (m) => m[1]!);
  }
  return t;
}

// ---------------------------------------------------------------- database index
class Verse {
  Verse(this.id, this.shabadId, this.order, this.gurmukhi, this.source, this.ang, this.heading, this.key);
  final int id, shabadId, order, ang;
  final String gurmukhi, source, key;
  final bool heading;
}

class Db {
  final verses = <Verse>[];
  final long = <String, List<Verse>>{}; // key prefix (8) -> verses with keys >= 8 long
  final short = <String, List<Verse>>{}; // full key (4-7 long)

  Db(String path) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    for (final r in db.select('SELECT id, shabad_id, verse_order, gurmukhi, source_id, ang, is_heading FROM verses')) {
      final g = (r['gurmukhi'] as String?) ?? '';
      final k = keyOf(g);
      if (k.length < 4) continue;
      final v = Verse(r['id'] as int, r['shabad_id'] as int, r['verse_order'] as int? ?? 0, g, (r['source_id'] as String?) ?? '',
          r['ang'] as int? ?? 0, (r['is_heading'] as int? ?? 0) == 1, k);
      verses.add(v);
      if (k.length >= 8) {
        (long[k.substring(0, 8)] ??= []).add(v);
      } else {
        (short[k] ??= []).add(v);
      }
    }
    db.close();
  }

  /// Every DB Tukk that appears complete inside [key]: (start, end, verse).
  List<(int, int, Verse)> find(String key) {
    final res = <(int, int, Verse)>[];
    for (var p = 0; p + 4 <= key.length; p++) {
      if (p + 8 <= key.length) {
        for (final v in long[key.substring(p, p + 8)] ?? const <Verse>[]) {
          if (key.startsWith(v.key, p)) res.add((p, p + v.key.length, v));
        }
      }
      for (var l = 4; l <= 7 && p + l <= key.length; l++) {
        for (final v in short[key.substring(p, p + l)] ?? const <Verse>[]) {
          res.add((p, p + l, v));
        }
      }
    }
    return res;
  }
}

// ---------------------------------------------------------------- quote matching
class Cover {
  Cover(this.shabadId, this.parts);
  final int shabadId;
  final List<(int, int, Verse)> parts; // chosen, sorted, no overlaps
  int get covered => parts.fold(0, (s, p) => s + p.$2 - p.$1);
  int get content => parts.where((p) => !p.$3.heading).fold(0, (s, p) => s + p.$2 - p.$1);
  int get start => parts.first.$1;
  int get end => parts.last.$2;
  bool get contiguous {
    for (var i = 1; i < parts.length; i++) {
      if (parts[i].$1 != parts[i - 1].$2) return false;
    }
    return true;
  }
}

/// Best covering of the quote with Tukks of one Shabad (max matched letters, no overlaps).
Cover _bestFor(int shabadId, List<(int, int, Verse)> ms) {
  ms.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1));
  final best = List<int>.filled(ms.length + 1, 0);
  final take = List<bool>.filled(ms.length + 1, false);
  final prev = List<int>.filled(ms.length + 1, 0);
  for (var i = 1; i <= ms.length; i++) {
    final m = ms[i - 1];
    var j = i - 1;
    while (j > 0 && ms[j - 1].$2 > m.$1) {
      j--;
    }
    final w = best[j] + (m.$2 - m.$1);
    if (w > best[i - 1]) {
      best[i] = w;
      take[i] = true;
      prev[i] = j;
    } else {
      best[i] = best[i - 1];
    }
  }
  final parts = <(int, int, Verse)>[];
  for (var i = ms.length; i > 0;) {
    if (take[i]) {
      parts.add(ms[i - 1]);
      i = prev[i];
    } else {
      i--;
    }
  }
  return Cover(shabadId, parts.reversed.toList());
}

class Quote {
  Quote(this.topic, this.number, this.page, this.ascii);
  final int topic, number, page;
  String ascii;
  late String gurmukhi, key, kind, reason;
  Cover? cover;
  List<Cover> others = [];

  int get rank => const {'A': 3, 'B': 2, 'C': 1, 'D': 0}[kind]!;
}

/// Matches the quote as cleaned while splitting, and again after the strong repeat clean-up
/// (only for PDFs that repeat their text); keeps the better result.
void classify(Quote q, Db db, {required bool strong}) {
  _classify(q, q.ascii, db);
  if (!strong || q.kind == 'A') return;
  final alt = Quote(q.topic, q.number, q.page, q.ascii);
  _classify(alt, collapseStrong(q.ascii), db);
  final better = alt.rank > q.rank || (alt.rank == q.rank && (alt.cover?.covered ?? 0) * q.key.length > (q.cover?.covered ?? 0) * alt.key.length);
  if (better) {
    q
      ..gurmukhi = alt.gurmukhi
      ..key = alt.key
      ..kind = alt.kind
      ..reason = alt.reason
      ..cover = alt.cover
      ..others = alt.others;
  }
}

void _classify(Quote q, String ascii, Db db) {
  q.gurmukhi = _display(toGurmukhi(ascii));
  q.key = keyOf(q.gurmukhi);
  q.cover = null;
  q.others = [];
  if (q.key.length < 4) {
    q.kind = 'D';
    q.reason = 'no Gurmukhi text';
    return;
  }
  final byShabad = <int, List<(int, int, Verse)>>{};
  for (final m in db.find(q.key)) {
    (byShabad[m.$3.shabadId] ??= []).add(m);
  }
  final covers = [for (final e in byShabad.entries) _bestFor(e.key, e.value)]
    ..sort((a, b) => b.content != a.content ? b.content.compareTo(a.content) : b.covered.compareTo(a.covered));
  if (covers.isEmpty || covers.first.content < _minContent) {
    q.kind = 'D';
    q.reason = 'not found in the database';
    return;
  }
  final best = covers.first;
  q.cover = best;
  q.others = covers.skip(1).where((c) => c.content == best.content && c.covered == best.covered).toList();
  final n = q.key.length;
  if (q.others.isNotEmpty) {
    q.kind = 'C';
    q.reason = 'same Tukks found in ${q.others.length + 1} Shabads';
  } else if (best.covered == n && best.contiguous) {
    q.kind = 'A';
    q.reason = '';
  } else if (best.contiguous) {
    q.kind = 'B';
    final before = best.start, after = n - best.end;
    q.reason = 'extra text${before > 0 ? ' before ($before letters)' : ''}${after > 0 ? ' after ($after letters)' : ''}';
  } else {
    q.kind = 'C';
    q.reason = 'only partly found (${(100 * best.covered / n).round()}% of the letters)';
  }
}

/// Decomposed vowel letters -> normal letters, for reading.
String _display(String g) => g
    .replaceAll('ਅਾ', 'ਆ')
    .replaceAll('ੲਿ', 'ਇ')
    .replaceAll('ੲੀ', 'ਈ')
    .replaceAll('ੲੇ', 'ਏ')
    .replaceAll('ੳੁ', 'ਉ')
    .replaceAll('ੳੂ', 'ਊ')
    .replaceAll('ੳੋ', 'ਓ')
    .replaceAll('ਅੈ', 'ਐ')
    .replaceAll('ਅੌ', 'ਔ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

// ---------------------------------------------------------------- PDF text -> topics / quotes
final _marker = RegExp(r'(?<![\d.])(\d{1,3}) ?\.(?!\d)');

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('usage: dart run bin/pdf_collections.dart <extracted.txt> <outDir> [--clean] [--from-page N]');
    exit(1);
  }
  final clean = args.contains('--clean');
  final fi = args.indexOf('--from-page');
  final fromPage = fi >= 0 ? int.parse(args[fi + 1]) : 2;
  final si = args.indexOf('--starts');
  final starts = si >= 0 ? args[si + 1].split(',').map(int.parse).toSet() : null;
  final outDir = Directory(args[1])..createSync(recursive: true);

  // pages
  final pages = <(int, String)>[];
  final raw = File(args[0]).readAsStringSync();
  for (final part in raw.split(RegExp(r'^=== page ', multiLine: true)).skip(1)) {
    final nl = part.indexOf('\n');
    final n = int.parse(part.substring(0, nl).trim());
    if (n < fromPage) continue;
    var text = part.substring(nl + 1).replaceAll(RegExp(r'\s+'), ' ');
    if (!clean) text = collapse(text);
    pages.add((n, text));
  }

  // topics and quotes
  final titles = <String>[];
  final titlePages = <int>[];
  final quotes = <Quote>[];
  final warnings = <String>[];
  var pending = StringBuffer(); // text before the first quote of a topic
  Quote? cur;
  for (final (page, text) in pages) {
    var pos = 0;
    // a new topic starts on this page (from the PDF's index)
    var topicHere = starts != null && starts.contains(page);
    for (final m in _marker.allMatches(text)) {
      final num = int.parse(m[1]!);
      final before = text.substring(pos, m.start);
      pos = m.end;
      if (cur != null && num == cur.number && !topicHere) {
        cur.ascii += before; // "28." again: a left-over copy of the same quote's start
        continue;
      }
      if (starts != null ? (topicHere || cur == null) : num == 1) {
        // new topic: its title is the text after the last ॥ of the previous quote
        var title = before;
        if (starts != null && num != 1) warnings.add('page $page: topic starts with quote $num');
        topicHere = false;
        if (cur != null) {
          final all = cur.ascii + before;
          final cut = all.lastIndexOf(']');
          cur.ascii = cut >= 0 ? all.substring(0, cut + 1) : all;
          title = cut >= 0 ? all.substring(cut + 1) : '';
        } else {
          title = pending.toString() + before;
        }
        titles.add(_display(toGurmukhi(title)));
        titlePages.add(page);
      } else if (cur != null) {
        cur.ascii += before;
        if (num != cur.number + 1) warnings.add('page $page: quote ${cur.number} is followed by $num (topic "${titles.last}")');
      } else {
        pending.write(before);
        continue;
      }
      cur = Quote(titles.length - 1, num, page, '');
      quotes.add(cur);
    }
    if (cur != null) {
      cur.ascii += text.substring(pos);
    } else {
      pending.write(text.substring(pos));
    }
  }

  final db = Db(_shabadsDb);
  for (final q in quotes) {
    classify(q, db, strong: !clean);
  }

  // ---------------------------------------------------------------- output
  final kinds = {'A': 0, 'B': 0, 'C': 0, 'D': 0};
  for (final q in quotes) {
    kinds[q.kind] = kinds[q.kind]! + 1;
  }
  final md = StringBuffer()
    ..writeln('# ${File(args[0]).uri.pathSegments.last}')
    ..writeln()
    ..writeln('${titles.length} topics, ${quotes.length} quotes.')
    ..writeln()
    ..writeln('- **A sure** (complete Tukks of one Shabad, exact): ${kinds['A']}')
    ..writeln('- **B Gurbani + extra text** (extra text not in the DB, often a dharna; not included yet): ${kinds['B']}')
    ..writeln('- **C doubt** (to check): ${kinds['C']}')
    ..writeln('- **D not found** (dharna / not in the DB; not included): ${kinds['D']}')
    ..writeln();
  // B/C quotes whose Shabad is still clear: 2+ complete Tukks of one Shabad, no other Shabad
  // as good, and at least half of the quote's letters matched.
  bool shabadClear(Quote q) =>
      (q.kind == 'B' || q.kind == 'C') &&
      q.others.isEmpty &&
      q.cover != null &&
      q.cover!.parts.where((p) => !p.$3.heading).length >= 2 &&
      q.cover!.covered * 2 >= q.key.length;
  final clear = quotes.where(shabadClear).toList();
  final sources = <String, int>{};
  for (final q in quotes.where((q) => q.kind == 'A')) {
    final s = q.cover!.parts.first.$3.source;
    sources[s] = (sources[s] ?? 0) + 1;
  }
  md
    ..writeln('B/C where the Shabad is still clear (2+ complete Tukks of one Shabad, half the text or more): ${clear.length}')
    ..writeln()
    ..writeln('Sure quotes by source (G = Guru Granth Sahib, D = Dasam, B = Bhai Gurdas Vaaran, ...): $sources')
    ..writeln();
  stdout.writeln('B/C with clear Shabad: ${clear.length}; A by source: $sources');
  if (_unknown.isNotEmpty) md.writeln('Unknown font characters: $_unknown\n');
  if (warnings.isNotEmpty) {
    md.writeln('## Numbering warnings\n');
    for (final w in warnings) {
      md.writeln('- $w');
    }
    md.writeln();
  }
  String v(Verse x) => '${x.gurmukhi} (${x.source == 'G' ? 'Ang ${x.ang}' : '${x.source} ${x.ang}'}, Shabad ${x.shabadId}, Tukk ${x.id})';
  Verse firstTukk(Cover c) => c.parts.firstWhere((p) => !p.$3.heading, orElse: () => c.parts.first).$3;

  // review.md: one checkbox per quote that is not sure but has Gurbani found in it.
  final review = StringBuffer()
    ..writeln('# Review: ${File(args[0]).uri.pathSegments.last}')
    ..writeln()
    ..writeln('Only exact matches are added. Put an x in the box to add a Shabad too: `- [x]`.')
    ..writeln('Where 2+ Shabads are offered, write the letter instead: `- [b]`. Leave `[ ]` to skip.')
    ..writeln()
    ..writeln('"Shabad clear" = 2+ complete Tukks of this one Shabad matched exactly; the rest of the')
    ..writeln('PDF text did not match (typo, left-over copy, or a dharna mixed in).')
    ..writeln();
  final jsonTopics = <Map<String, dynamic>>[];
  for (var t = 0; t < titles.length; t++) {
    final qs = quotes.where((q) => q.topic == t).toList();
    final sureShabads = {for (final q in qs.where((q) => q.kind == 'A')) q.cover!.shabadId};
    final reviewItems = <Map<String, dynamic>>[];
    final notFound = <Quote>[];
    review.writeln('## ${t + 1}. ${titles[t]}\n');
    for (final q in qs.where((q) => q.kind != 'A')) {
      if (q.cover == null) {
        notFound.add(q);
        continue;
      }
      final id = '${t + 1}.${q.number}';
      final options = [q.cover!, ...q.others];
      if (options.length == 1 && sureShabads.contains(q.cover!.shabadId)) {
        continue; // this Shabad is already added from another quote of the topic
      }
      final label = options.length > 1
          ? '${options.length} Shabads have these Tukks'
          : shabadClear(q)
              ? 'Shabad clear'
              : 'only partly found';
      if (options.length == 1) {
        review.writeln('- [ ] $id (p.${q.page}) $label: ${v(firstTukk(q.cover!))}');
      } else {
        review.writeln('- [ ] $id (p.${q.page}) $label:');
        for (var i = 0; i < options.length && i < 6; i++) {
          review.writeln('  - ${String.fromCharCode(97 + i)}) ${v(firstTukk(options[i]))}');
        }
      }
      review.writeln('  - PDF: ${q.gurmukhi}');
      reviewItems.add({
        'id': id,
        'options': [
          for (final o in options.take(6)) {'shabad_id': '${o.shabadId}', 'verse_id': '${firstTukk(o).id}', 'source': firstTukk(o).source}
        ],
      });
    }
    if (notFound.isNotEmpty) {
      review.writeln('\nNot found in the database (dharna or heavy typos; not added):\n');
      for (final q in notFound) {
        review.writeln('- ${t + 1}.${q.number} (p.${q.page}): ${q.gurmukhi}');
      }
    }
    review.writeln();
    md.writeln('## ${t + 1}. ${titles[t]} (page ${titlePages[t]}; ${qs.where((q) => q.kind == 'A').length} sure of ${qs.length})\n');
    final seen = <int>{};
    final entries = <Map<String, dynamic>>[];
    for (final q in qs) {
      final head = '**${q.number}** (p.${q.page}) ${q.kind}';
      if (q.kind == 'A') {
        final first = q.cover!.parts.firstWhere((p) => !p.$3.heading, orElse: () => q.cover!.parts.first).$3;
        final dup = !seen.add(q.cover!.shabadId);
        md.writeln('- $head: ${v(first)}${q.cover!.parts.length > 1 ? ' + ${q.cover!.parts.length - 1} more Tukks' : ''}${dup ? ' — same Shabad again in this topic (kept once)' : ''}');
        if (!dup) {
          entries.add({'shabad_id': '${first.shabadId}', 'verse_id': '${first.id}', 'source': first.source, 'quote': q.number, 'page': q.page});
        }
      } else {
        md.writeln('- $head — ${q.reason}');
        md.writeln('  - PDF: ${q.gurmukhi}');
        if (q.cover != null) {
          for (final p in q.cover!.parts) {
            md.writeln('  - found: ${v(p.$3)}');
          }
          for (final o in q.others.take(4)) {
            md.writeln('  - also in Shabad ${o.shabadId}: ${v(o.parts.first.$3)}');
          }
        }
      }
    }
    md.writeln();
    jsonTopics.add({'title': titles[t], 'page': titlePages[t], 'sure': entries, 'review': reviewItems});
  }
  File('${outDir.path}/report.md').writeAsStringSync(md.toString());
  File('${outDir.path}/review.md').writeAsStringSync(review.toString());
  File('${outDir.path}/matches.json')
      .writeAsStringSync(const JsonEncoder.withIndent('  ').convert({'pdf': args[0], 'counts': kinds, 'topics': jsonTopics}));
  stdout.writeln('${titles.length} topics, ${quotes.length} quotes: $kinds -> ${outDir.path}/report.md');
  if (_unknown.isNotEmpty) stdout.writeln('unknown font characters: $_unknown');
  if (warnings.isNotEmpty) stdout.writeln('${warnings.length} numbering warnings (see report)');
}
