// Builds the website's voice index file from shabads_offline.sqlite.
//
//   dart run bin/build_web_voice_index.dart [path/to/shabads_offline.sqlite]
//
// The website has no local database, so it downloads this small file (once per
// browser, from jsDelivr / raw GitHub, see AppConstants.webVoiceIndexUrls) and
// matches spoken Tukks in memory with the same classes the app uses
// ([WebVoiceIndex]). Read only: the database is not changed.
//
// Output: web_data/voice_index_v<VoiceText.version>.txt.gz (format: WebVoiceIndex.parse).
// After a new file is committed and pushed, point AppConstants.webVoiceIndexCommit
// to that commit. Then the real recognizer transcripts of bin/check_voice_index.dart
// are run through the file and their ranks printed.
// Design notes: docs/flows/shabad/voice_search_web.md
import 'dart:convert';
import 'dart:io';

import 'package:gurbani_voice_search/features/search/data/web_voice_index.dart';
import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_text.dart';
import 'package:sqlite3/sqlite3.dart';

import 'check_voice_index.dart' show cases;

Future<void> main(List<String> args) async {
  final path = args.isNotEmpty ? args.first : 'assets/database/shabads_offline.sqlite';
  if (!File(path).existsSync()) {
    stderr.writeln('Database not found: $path');
    exit(1);
  }
  final sw = Stopwatch()..start();
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  final cols = db.select('PRAGMA table_info(verses)').map((r) => r['name'] as String).toSet();
  final hasHeading = cols.contains('is_heading');

  String clean(Object? v) => (v?.toString() ?? '').replaceAll(RegExp(r'[\t\r\n]'), ' ').trim();

  final out = StringBuffer()..writeln(WebVoiceIndex.header(VoiceText.version));
  for (final r in db.select('SELECT id, name_en FROM sources ORDER BY id')) {
    out.writeln('S\t${clean(r['id'])}\t${clean(r['name_en'])}');
  }
  for (final r in db.select('SELECT id, name_en FROM writers ORDER BY id')) {
    out.writeln('W\t${r['id']}\t${clean(r['name_en'])}');
  }
  for (final r in db.select('SELECT id, name_en FROM raags ORDER BY id')) {
    out.writeln('R\t${r['id']}\t${clean(r['name_en'])}');
  }
  final ak = db.select("SELECT 1 FROM sqlite_master WHERE name = 'amrit_keertan'").isNotEmpty
      ? db.select('SELECT DISTINCT shabad_id FROM amrit_keertan ORDER BY shabad_id').map((r) => r['shabad_id']).join(',')
      : '';
  out.writeln('A\t$ak');

  // Headings never show in search results (bin/mark_headings.dart), so they are left out.
  var lines = 0;
  for (final r in db.select('SELECT id, shabad_id, source_id, ang, writer_id, raag_id, gurmukhi FROM verses '
      '${hasHeading ? 'WHERE is_heading = 0 ' : ''}ORDER BY id')) {
    final gurmukhi = clean(r['gurmukhi']);
    if (VoiceText.fold(gurmukhi).isEmpty) continue;
    out.writeln([
      r['id'],
      r['shabad_id'],
      clean(r['source_id']),
      r['ang'] ?? '',
      r['writer_id'] ?? '',
      r['raag_id'] ?? '',
      gurmukhi,
    ].join('\t'));
    lines++;
  }
  db.close();

  final text = out.toString();
  final gz = GZipCodec(level: 9).encode(utf8.encode(text));
  final file = File('web_data/voice_index_v${VoiceText.version}.txt.gz');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(gz);
  stdout.writeln('Wrote ${file.path}: $lines Tukks, ${(text.length / 1e6).toStringAsFixed(1)} M characters, '
      '${(gz.length / 1e6).toStringAsFixed(2)} MB gzip, in ${sw.elapsedMilliseconds} ms');

  // Check: the real transcripts through the file, exactly as the website does it.
  sw.reset();
  final index = await WebVoiceIndex.parse(utf8.decode(gzip.decode(file.readAsBytesSync())));
  stdout.writeln('Parsed + indexed in ${sw.elapsedMilliseconds} ms');
  var first = 0;
  for (final c in cases) {
    final expected = c[1].split('|').toSet();
    final results = index.search(c[0]);
    final rank = results.indexWhere((r) => expected.contains(r.gurmukhi)) + 1;
    if (rank == 1) first++;
    stdout.writeln('${rank == 1 ? 'OK ' : 'MISS'} #${rank == 0 ? '-' : rank}  ${c[0]}');
  }
  stdout.writeln('$first / ${cases.length} at #1');
}
