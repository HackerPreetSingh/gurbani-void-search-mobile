// Adds the Shabads found by bin/pdf_collections.dart to the Collections
// (assets/prakarans/predefined_prakarans.json). Additive only: nothing is removed or renamed,
// and running it again adds nothing twice.
//
//   dart run bin/pdf_collections_apply.dart tool/pdf_collections/<name>.json temp/review/<name>
//
// * <name>.json: the parent folder (id + name) and, per PDF topic, the folder name or
//   "merge_into": <id of an existing folder>.
// * temp/review/<name>/matches.json: the exact matches (always added).
// * temp/review/<name>/review.md: lines ticked by the user (`- [x] 5.12`, or `- [b] 5.12` to
//   choose an offered Shabad) are added too.
// Then run `dart run bin/check_prakarans.dart` (fills titles, checks every id, tidies layout).
import 'dart:convert';
import 'dart:io';

const _jsonPath = 'assets/prakarans/predefined_prakarans.json';

Never _fail(String msg) {
  stderr.writeln('✗ $msg');
  exit(1);
}

String _slug(String name) {
  final english = name.split('(').first.trim().toLowerCase();
  return english.replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
}

Map<String, dynamic>? _find(List<dynamic> folders, String id) {
  for (final f in folders.cast<Map<String, dynamic>>()) {
    if (f['id'] == id) return f;
    final sub = _find((f['folders'] as List?) ?? const [], id);
    if (sub != null) return sub;
  }
  return null;
}

void main(List<String> args) {
  if (args.length != 2) _fail('usage: dart run bin/pdf_collections_apply.dart <config.json> <reviewDir>');
  final config = jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  final matches = jsonDecode(File('${args[1]}/matches.json').readAsStringSync()) as Map<String, dynamic>;
  final reviewFile = File('${args[1]}/review.md');
  final collections = jsonDecode(File(_jsonPath).readAsStringSync()) as Map<String, dynamic>;
  final root = collections['folders'] as List<dynamic>;

  final topics = (config['topics'] as List).cast<Map<String, dynamic>>();
  final found = (matches['topics'] as List).cast<Map<String, dynamic>>();
  if (topics.length != found.length) _fail('config has ${topics.length} topics, matches.json has ${found.length}');
  for (var i = 0; i < topics.length; i++) {
    String bare(Object? s) => '$s'.replaceAll(RegExp(r'\s'), '');
    // "pdf" (the title as read from the PDF) is optional: some PDFs only have good names in
    // their index, then the config lists topics in index order and the count must match.
    if (topics[i]['pdf'] != null && bare(topics[i]['pdf']) != bare(found[i]['title'])) _fail('topic ${i + 1}: config "${topics[i]['pdf']}" != PDF "${found[i]['title']}"');
  }

  // ticked review lines: "- [x] 5.12 ..." or "- [b] 5.12 ..."
  final approved = <String, int>{}; // "5.12" -> option index
  if (reviewFile.existsSync()) {
    for (final m in RegExp(r'^- \[([a-zA-Z])\] (\d+\.\d+) ', multiLine: true).allMatches(reviewFile.readAsStringSync())) {
      final c = m[1]!.toLowerCase();
      approved[m[2]!] = c == 'x' ? 0 : c.codeUnitAt(0) - 97;
    }
  }

  // parent folder for this PDF (created at the end of the Collections if new)
  final parentCfg = config['folder'] as Map<String, dynamic>;
  var parent = _find(root, parentCfg['id'] as String);
  if (parent == null) {
    parent = {'id': parentCfg['id'], 'name': parentCfg['name'], 'folders': <dynamic>[]};
    root.add(parent);
  }
  final subs = (parent['folders'] ??= <dynamic>[]) as List<dynamic>;

  var added = 0, already = 0, fromReview = 0;
  for (var i = 0; i < topics.length; i++) {
    final t = topics[i];
    final hasAny = (found[i]['sure'] as List).isNotEmpty ||
        ((found[i]['review'] as List?) ?? const []).any((r) => approved.containsKey((r as Map)['id']));
    if (!hasAny) continue; // nothing found / approved: no empty folder (e.g. a topic of only dharnas)
    Map<String, dynamic> folder;
    if (t['merge_into'] != null) {
      folder = _find(root, t['merge_into'] as String) ?? _fail('merge_into "${t['merge_into']}" not found');
    } else {
      final id = '${parentCfg['id']}_${_slug(t['name'] as String)}';
      folder = _find(root, id) ??
          (() {
            final f = <String, dynamic>{'id': id, 'name': t['name'], 'shabads': <dynamic>[]};
            subs.add(f);
            return f;
          })();
    }
    final shabads = (folder['shabads'] ??= <dynamic>[]) as List<dynamic>;
    final have = {for (final s in shabads.cast<Map<String, dynamic>>()) '${s['shabad_id']}'};

    void add(Map<String, dynamic> e, {bool review = false}) {
      if (!have.add('${e['shabad_id']}')) {
        already++;
        return;
      }
      shabads.add({'shabad_id': '${e['shabad_id']}', 'verse_id': '${e['verse_id']}'});
      added++;
      if (review) fromReview++;
    }

    for (final e in (found[i]['sure'] as List).cast<Map<String, dynamic>>()) {
      add(e);
    }
    for (final r in ((found[i]['review'] as List?) ?? const []).cast<Map<String, dynamic>>()) {
      final pick = approved[r['id']];
      if (pick == null) continue;
      final options = (r['options'] as List).cast<Map<String, dynamic>>();
      if (pick < 0 || pick >= options.length) _fail('review ${r['id']}: no option ${String.fromCharCode(97 + pick)}');
      add(options[pick], review: true);
    }
  }

  File(_jsonPath).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(collections)}\n');
  stdout.writeln('✓ Added $added Shabads ($fromReview from your review), $already were already there.');
  stdout.writeln('  Next: dart run bin/check_prakarans.dart');
}
