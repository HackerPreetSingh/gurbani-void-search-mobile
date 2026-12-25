// Builds the Nanakshahi calendar (SGPC Jantri) for the app from tool/calendar/sammat_*.txt.
// Used by tool/upload_db.sh option 10, which then uploads it:
//
//   dart run bin/build_calendar.dart
//
// Every March: add tool/calendar/sammat_<new>.txt (typed from the new SGPC Jantri, see
// tool/calendar/README.md), run this, read the review list, then publish.
//
// * Checks every file: 12 months in order (Chet .. Phagun), each 29-32 days, the months and
//   the years follow each other without gaps, every day number fits its month, known kinds.
// * English names may be left out when the same Gurmukhi name has one in another year's file.
// * Computes the Gregorian date of every occasion, writes
//     tool/calendar/nanakshahi_calendar.json          (uploaded; phones download it)
//     lib/features/calendar/data/calendar_builtin.g.dart (the copy inside the app)
//     temp/calendar/review_sammat_<n>.md               (list to check against the Jantri)
// * Compares with the copy online: when something changed, the version becomes
//   (online version + 1). Phones only use a higher version.
//
// Exit codes: 0 = ready to upload, 3 = same as online (nothing to publish), 1 = error.
import 'dart:convert';
import 'dart:io';

const _srcDir = 'tool/calendar';
const _jsonPath = 'tool/calendar/nanakshahi_calendar.json';
const _dartPath = 'lib/features/calendar/data/calendar_builtin.g.dart';
const _reviewDir = 'temp/calendar';
const _onlineUrls = [
  'https://github.com/HackerPreetSingh/gurbani-void-search-mobile/releases/download/offline-data/nanakshahi_calendar.json',
  'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/nanakshahi_calendar.json',
];

/// Nanakshahi months in order (Gurmukhi as in the Jantri, English).
const _months = [
  ('ਚੇਤ', 'Chet'),
  ('ਵੈਸਾਖ', 'Vaisakh'),
  ('ਜੇਠ', 'Jeth'),
  ('ਹਾੜ', 'Harh'),
  ('ਸਾਵਣ', 'Sawan'),
  ('ਭਾਦੋਂ', 'Bhadon'),
  ('ਅੱਸੂ', 'Assu'),
  ('ਕੱਤਕ', 'Katak'),
  ('ਮੱਘਰ', 'Maghar'),
  ('ਪੋਹ', 'Poh'),
  ('ਮਾਘ', 'Magh'),
  ('ਫੱਗਣ', 'Phagun'),
];
const _kinds = {'G': 'gurpurab', 'I': 'historic', 'B': 'bhagat', 'O': 'other'};
const _kindLabel = {'gurpurab': 'Gurpurab', 'historic': 'Itihasik', 'bhagat': 'Bhagat', 'other': 'Other'};

final _errors = <String>[];

class _Event {
  _Event(this.where, this.kind, this.month, this.day, this.lastDay, this.pa, this.en);
  final String where;
  final String kind;
  final int month;
  final int day;
  final int lastDay;
  final String pa;
  String en;
}

class _Month {
  _Month(this.index, this.start, this.masya, this.puranmashi);
  final int index;
  final DateTime start;
  final List<int> masya;
  final List<int> puranmashi;
  int days = 0;
}

class _Year {
  _Year(this.file);
  final String file;
  int sammat = 0;
  String source = '';
  DateTime? end;
  final months = <_Month>[];
  final events = <_Event>[];
}

DateTime? _date(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return null;
  final d = DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return d.month == int.parse(m[2]!) ? d : null;
}

String _key(DateTime d) => d.toIso8601String().substring(0, 10);

List<int>? _days(String s) {
  final out = <int>[];
  for (final p in s.split(',')) {
    final n = int.tryParse(p.trim());
    if (n == null) return null;
    out.add(n);
  }
  return out;
}

_Year _parse(File file) {
  final y = _Year(file.path);
  final lines = file.readAsLinesSync();
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    final where = '${file.path}:${i + 1}';
    if (line.isEmpty || line.startsWith('#')) continue;
    final word = line.split(RegExp(r'\s+'));
    switch (word.first) {
      case 'sammat':
        y.sammat = int.tryParse(word.length > 1 ? word[1] : '') ?? 0;
        if (y.sammat < 500) _errors.add('$where: "sammat <number>" expected');
      case 'source':
        y.source = line.substring(6).trim();
      case 'end':
        y.end = _date(word.length > 1 ? word[1] : '');
        if (y.end == null) _errors.add('$where: "end YYYY-MM-DD" expected (last day of Phagun)');
      case 'month':
        // month ਚੇਤ 2026-03-14 masya 06 puranmashi 20
        final index = _months.indexWhere((m) => m.$1 == (word.length > 1 ? word[1] : ''));
        final start = _date(word.length > 2 ? word[2] : '');
        final masyaAt = word.indexOf('masya'), purAt = word.indexOf('puranmashi');
        final masya = masyaAt > 0 && masyaAt + 1 < word.length ? _days(word[masyaAt + 1]) : null;
        final pur = purAt > 0 && purAt + 1 < word.length ? _days(word[purAt + 1]) : null;
        if (index < 0) {
          _errors.add(
            '$where: unknown month "${word.length > 1 ? word[1] : ''}" (use: ${_months.map((m) => m.$1).join(' ')})',
          );
        } else if (start == null) {
          _errors.add('$where: month start date YYYY-MM-DD expected');
        } else if (masya == null || pur == null) {
          _errors.add('$where: "masya <day[,day]> puranmashi <day[,day]>" expected');
        } else {
          y.months.add(_Month(index, start, masya, pur));
        }
      default:
        // G 04 | ਗੁਰਿਆਈ ਦਿਵਸ ... | Gurgaddi Divas, ...
        final parts = line.split('|').map((p) => p.trim()).toList();
        final head = parts.first.split(RegExp(r'\s+'));
        final kind = _kinds[head.first];
        final range = head.length == 2 ? RegExp(r'^(\d{1,2})(?:-(\d{1,2}))?$').firstMatch(head[1]) : null;
        if (kind == null || range == null || parts.length < 2 || parts[1].isEmpty) {
          _errors.add('$where: "<G|I|B|O> <day> | <Gurmukhi name> | <English name>" expected');
          continue;
        }
        if (y.months.isEmpty) {
          _errors.add('$where: occasion before the first "month" line');
          continue;
        }
        final day = int.parse(range[1]!);
        final last = range[2] == null ? day : int.parse(range[2]!);
        y.events.add(_Event(where, kind, y.months.last.index, day, last, parts[1], parts.length > 2 ? parts[2] : ''));
    }
  }
  return y;
}

void _check(_Year y) {
  final f = y.file;
  if (y.sammat == 0) _errors.add('$f: no "sammat" line');
  if (y.end == null) _errors.add('$f: no "end" line');
  if (y.months.length != 12) {
    _errors.add('$f: ${y.months.length} months, 12 expected');
    return;
  }
  for (var i = 0; i < 12; i++) {
    final m = y.months[i];
    if (m.index != i) _errors.add('$f: month ${i + 1} should be ${_months[i].$1}, found ${_months[m.index].$1}');
    final next = i < 11 ? y.months[i + 1].start : y.end?.add(const Duration(days: 1));
    if (next == null) continue;
    m.days = next.difference(m.start).inDays;
    if (m.days < 29 || m.days > 32) {
      _errors.add(
        '$f: ${_months[i].$1} would have ${m.days} days (starts ${_key(m.start)}, next starts ${_key(next)})',
      );
    }
    for (final d in [...m.masya, ...m.puranmashi]) {
      if (d < 1 || d > m.days) _errors.add('$f: ${_months[i].$1}: Masya/Puranmashi day $d is outside the month');
    }
  }
  for (final e in y.events) {
    final m = y.months[e.month];
    if (e.day < 1 || e.lastDay < e.day || e.lastDay > m.days) {
      _errors.add(
        '${e.where}: day ${e.day}${e.lastDay != e.day ? '-${e.lastDay}' : ''} does not fit '
        '${_months[e.month].$1} (${m.days} days)',
      );
    }
  }
  final seen = <String>{};
  for (final e in y.events) {
    if (!seen.add('${e.month}|${e.day}|${e.pa}')) _errors.add('${e.where}: the same occasion is listed twice');
  }
}

Future<Map<String, dynamic>?> _online() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    for (final url in _onlineUrls) {
      try {
        final req = await client.getUrl(Uri.parse('$url?check=${DateTime.now().millisecondsSinceEpoch}'));
        final res = await req.close();
        if (res.statusCode == 200) return jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
        await res.drain<void>();
      } catch (_) {
        // try the next host
      }
    }
    return null;
  } finally {
    client.close(force: true);
  }
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _nice(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day} ${_monthsEn[d.month - 1]} ${d.year}';

Future<void> main() async {
  final files =
      Directory(
          _srcDir,
        ).listSync().whereType<File>().where((f) => RegExp(r'sammat_\d+\.txt$').hasMatch(f.path)).toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) {
    stderr.writeln('✗ No $_srcDir/sammat_<number>.txt files.');
    exit(1);
  }
  final years = files.map(_parse).toList()..sort((a, b) => a.sammat.compareTo(b.sammat));
  years.forEach(_check);
  for (var i = 1; i < years.length; i++) {
    final prevEnd = years[i - 1].end, start = years[i].months.firstOrNull?.start;
    if (years[i].sammat != years[i - 1].sammat + 1) {
      _errors.add('Sammat ${years[i].sammat} does not follow ${years[i - 1].sammat}');
    } else if (prevEnd != null && start != null && start.difference(prevEnd).inDays != 1) {
      _errors.add('Sammat ${years[i].sammat} starts ${_key(start)}, but ${years[i - 1].sammat} ends ${_key(prevEnd)}');
    }
  }

  // English names: fill in from another year with the same Gurmukhi name.
  final english = <String, String>{};
  for (final e in years.expand((y) => y.events)) {
    if (e.en.isNotEmpty) english.putIfAbsent(e.pa, () => e.en);
  }
  for (final e in years.expand((y) => y.events)) {
    if (e.en.isEmpty) e.en = english[e.pa] ?? '';
    if (e.en.isEmpty) _errors.add('${e.where}: needs an English name (after a second "|")');
  }

  if (_errors.isNotEmpty) {
    stderr.writeln('\n✗ Please fix:\n  ${_errors.join('\n  ')}');
    exit(1);
  }

  // ---- build
  final out = <Map<String, dynamic>>[];
  for (final y in years) {
    DateTime at(int month, int day) => y.months[month].start.add(Duration(days: day - 1));
    final events = [...y.events]
      ..sort((a, b) {
        final c = at(a.month, a.day).compareTo(at(b.month, b.day));
        return c != 0 ? c : _kinds.values.toList().indexOf(a.kind).compareTo(_kinds.values.toList().indexOf(b.kind));
      });
    out.add({
      'sammat': y.sammat,
      'source': y.source,
      'months': [
        for (final m in y.months)
          {
            'pa': _months[m.index].$1,
            'en': _months[m.index].$2,
            'start': _key(m.start),
            'days': m.days,
            'masya': [for (final d in m.masya) _key(at(m.index, d))],
            'puranmashi': [for (final d in m.puranmashi) _key(at(m.index, d))],
          },
      ],
      'events': [
        for (final e in events)
          {
            'date': _key(at(e.month, e.day)),
            if (e.lastDay != e.day) 'days': e.lastDay - e.day + 1,
            'kind': e.kind,
            'pa': e.pa,
            'en': e.en,
          },
      ],
    });

    // Review list (temp/ is not committed).
    final r = StringBuffer()
      ..writeln('# Nanakshahi calendar, Sammat ${y.sammat}: check against the Jantri')
      ..writeln()
      ..writeln('Source: ${y.source}')
      ..writeln()
      ..writeln('| Month | Starts (Sangrand) | Days | Masya | Puranmashi |')
      ..writeln('|---|---|---|---|---|');
    for (final m in y.months) {
      String list(List<int> ds) => ds.map((d) => '$d (${_nice(at(m.index, d)).substring(4)})').join(', ');
      r.writeln(
        '| ${_months[m.index].$1} ${_months[m.index].$2} | ${_nice(m.start)} | ${m.days} | '
        '${list(m.masya)} | ${list(m.puranmashi)} |',
      );
    }
    r
      ..writeln()
      ..writeln('| Date | Nanakshahi | Kind | Occasion |')
      ..writeln('|---|---|---|---|');
    for (final e in events) {
      final range = e.lastDay != e.day ? '${e.day}-${e.lastDay}' : '${e.day}';
      final to = e.lastDay != e.day ? ' to ${_nice(at(e.month, e.lastDay))}' : '';
      r.writeln(
        '| ${_nice(at(e.month, e.day))}$to | $range ${_months[e.month].$1} | ${_kindLabel[e.kind]} | '
        '${e.pa}<br>${e.en} |',
      );
    }
    Directory(_reviewDir).createSync(recursive: true);
    File('$_reviewDir/review_sammat_${y.sammat}.md').writeAsStringSync(r.toString());
    stdout.writeln(
      'Sammat ${y.sammat}: ${_key(y.months.first.start)} to ${_key(y.end!)}, ${events.length} occasions '
      '(${_kinds.values.map((k) => '${events.where((e) => e.kind == k).length} ${_kindLabel[k]}').join(', ')}). '
      'Review list: $_reviewDir/review_sammat_${y.sammat}.md',
    );
  }

  // ---- version: compare with what is online
  final online = await _online();
  final onlineVersion = (online?['version'] as num?)?.toInt() ?? 0;
  final changed = online == null || jsonEncode(online['years']) != jsonEncode(out);
  final localFile = File(_jsonPath);
  var version = 0;
  if (localFile.existsSync()) {
    try {
      version = ((jsonDecode(localFile.readAsStringSync()) as Map)['version'] as num).toInt();
    } catch (_) {}
  }
  if (changed && version <= onlineVersion) version = onlineVersion + 1;
  if (version < 1) version = 1;

  final json = {'version': version, 'years': out};
  // One occasion per line: readable diffs.
  final text = const JsonEncoder.withIndent(' ')
      .convert(json)
      .replaceAllMapped(
        RegExp(r'\{\n\s+("date"[^}]*?)\n\s+\}', dotAll: true),
        (m) => '{${m[1]!.replaceAll(RegExp(r',\n\s+'), ', ')}}',
      );
  localFile.writeAsStringSync('$text\n');
  if (jsonEncode(json).contains('"""')) {
    stderr.writeln('✗ The calendar text contains """ (cannot be put into $_dartPath).');
    exit(1);
  }
  File(_dartPath)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(
      '// GENERATED by bin/build_calendar.dart from tool/calendar/sammat_*.txt. Do not edit.\n'
      '// The Nanakshahi calendar inside the app; a newer published copy replaces it (CalendarRepository).\n'
      '// ignore_for_file: prefer_single_quotes\n'
      'const builtInCalendarJson = r"""\n${jsonEncode(json)}\n""";\n',
    );
  stdout.writeln('✓ Wrote $_jsonPath and $_dartPath (version $version).');

  if (!changed && version == onlineVersion) {
    stdout.writeln('\nThe calendar is the same as the published version $onlineVersion. Nothing to publish.');
    exit(3);
  }
  stdout.writeln(
    'Online: ${online == null ? 'none (or offline)' : 'version $onlineVersion'} → publishing version $version.',
  );
}
