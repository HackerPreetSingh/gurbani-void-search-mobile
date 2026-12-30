// Adds Vishrams from the Shabad OS database to Tukks that have none from BaniDB:
// Sri Dasam Granth and Bhai Gurdas Ji's Vaaran (BaniDB has Vishrams for almost
// all of Sri Guru Granth Sahib Ji, but hardly any for these). Additive: only empty
// `visraams` are filled, nothing else changes. Run after the sync scripts.
//
//   dart run bin/add_vishrams.dart [db paths…]
//   (default: both databases in assets/database/)
//
// Source: @shabados/database on npm (Gurbani texts marked public domain by Shabad OS;
// credited in About). The pinned package is downloaded once into temp/shabados/ and
// checked against its npm checksum. A Tukk is filled only when its words are exactly
// the same in both databases; Tukks of Sri Guru Granth Sahib Ji are never touched.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import 'src/shabados_vishrams.dart';

const _version = '5.0.0-next.0';
const _integrity = 'sha512-+kURhYFREghaksJ9lsGXmYStV8KkcU/5C4A+gHWoBD2RaDIYL2NsqP0N6YrRg6MuBaIzgnrtOiJUOC5lbP26YA==';
const _tarball = 'https://registry.npmjs.org/@shabados/database/-/database-$_version.tgz';

/// Shabad OS texts used: Sri Dasam Granth (SGPC Das Granthi) and Vaaran Bhai Gurdas Ji.
const _assets = ['DGDG', 'VGRG'];

/// Our sources they fill (verses.source_id in the Shabads database).
const _ourSources = ['D', 'B'];

const _shabadsDb = 'assets/database/shabads_offline.sqlite';

Future<void> main(List<String> args) async {
  final paths = args.isNotEmpty ? args : [_shabadsDb, 'assets/database/nitnem_offline.sqlite'];
  final shabadOs = await _shabadOsDb();
  final pauses = _shabadOsTukks(shabadOs);
  print('Shabad OS $_version: ${pauses.length} Tukks with Vishrams (Dasam Granth + Vaaran)');

  // Nitnem verses have their own ids and no Granth: they are matched by text, and only
  // when that text is a Dasam / Vaaran Tukk in the Shabads database (never SGGS).
  final allowed = _dasamVaaranKeys(File(_shabadsDb).existsSync() ? _shabadsDb : paths.first);

  for (final path in paths) {
    final db = sqlite3.open(path);
    final isShabads = db.select("SELECT 1 FROM sqlite_master WHERE name = 'bani_verses'").isEmpty;
    final rows = isShabads
        ? db.select(
            'SELECT id, gurmukhi, visraams FROM verses WHERE source_id IN (${_ourSources.map((_) => '?').join(',')})',
            _ourSources,
          )
        : db.select('SELECT id, gurmukhi, visraams FROM verses');
    var empty = 0, filled = 0;
    final update = db.prepare('UPDATE verses SET visraams = ? WHERE id = ?');
    db.execute('BEGIN');
    for (final r in rows) {
      if (!hasNoVishrams(r['visraams'] as String?)) continue;
      final ours = (r['gurmukhi'] as String?) ?? '';
      final key = matchKey(ours);
      if (!isShabads && !allowed.contains(key)) continue;
      empty++;
      final theirs = pauses[key];
      if (theirs == null) continue;
      final json = visraamsFor(ours, theirs);
      if (json == null) continue;
      update.execute([json, r['id']]);
      filled++;
    }
    db.execute('COMMIT');
    update.close();
    print('$path: $filled of $empty Tukks without Vishrams filled from Shabad OS');
    db.close();
  }
  shabadOs.close();
}

/// Shabad OS Tukks with pauses, by [matchKey]. A text found twice with different
/// pauses is left out (no guessing which one is meant).
Map<String, String> _shabadOsTukks(Database db) {
  final out = <String, String>{};
  final conflicting = <String>{};
  final rows = db.select(
    "SELECT data FROM asset_lines WHERE type = 'primary' AND asset_id IN (${_assets.map((_) => '?').join(',')})",
    _assets,
  );
  for (final r in rows) {
    final text = r['data'] as String;
    if (pausesOf(text).isEmpty) continue;
    final key = matchKey(text);
    final before = out[key];
    if (before == null) {
      out[key] = text;
    } else if (jsonEncode(pausesOf(before).map((p) => [p.n, p.t]).toList()) !=
        jsonEncode(pausesOf(text).map((p) => [p.n, p.t]).toList())) {
      conflicting.add(key);
    }
  }
  conflicting.forEach(out.remove);
  return out;
}

/// [matchKey]s of the Dasam Granth / Vaaran Tukks in the Shabads database, minus any
/// text that is also a Tukk of Sri Guru Granth Sahib Ji.
Set<String> _dasamVaaranKeys(String shabadsPath) {
  final db = sqlite3.open(shabadsPath, mode: OpenMode.readOnly);
  final keys = <String>{};
  final sggs = <String>{};
  for (final r in db.select('SELECT gurmukhi, source_id FROM verses')) {
    final key = matchKey((r['gurmukhi'] as String?) ?? '');
    if (r['source_id'] == 'G') {
      sggs.add(key);
    } else if (_ourSources.contains(r['source_id'])) {
      keys.add(key);
    }
  }
  db.close();
  return keys.difference(sggs);
}

/// The Shabad OS database file, downloaded (and checked) the first time.
Future<Database> _shabadOsDb() async {
  final dir = Directory('temp/shabados/$_version');
  final file = File('${dir.path}/package/dist/master.sqlite');
  if (!file.existsSync()) {
    dir.createSync(recursive: true);
    final tgz = File('${dir.path}/database.tgz');
    print('Downloading Shabad OS database $_version …');
    final client = HttpClient();
    final response = await (await client.getUrl(Uri.parse(_tarball))).close();
    if (response.statusCode != 200) throw StateError('Download failed: HTTP ${response.statusCode}');
    await response.pipe(tgz.openWrite());
    client.close();
    final sum = 'sha512-${base64.encode(sha512.convert(await tgz.readAsBytes()).bytes)}';
    if (sum != _integrity) {
      tgz.deleteSync();
      throw StateError('Shabad OS download has the wrong checksum');
    }
    final tar = await Process.run('tar', ['-xzf', tgz.path, '-C', dir.path, 'package/dist/master.sqlite']);
    if (tar.exitCode != 0) throw StateError('Unpacking failed: ${tar.stderr}');
    tgz.deleteSync();
  }
  return sqlite3.open(file.path, mode: OpenMode.readOnly);
}
