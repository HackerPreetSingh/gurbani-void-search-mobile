// Marks heading lines ("ਆਸਾ ਮਹਲਾ ੫ ॥", "ਪਉੜੀ ॥", "ਰਾਮ ਬਾਚ ॥" …) in built databases
// so search can skip them (reading screens still show them). Additive: adds
// the column verses.is_heading (1 = heading); no existing data changes.
//
//   dart run bin/mark_headings.dart [db paths…]
//   (default: both databases in assets/database/; run after the sync scripts)
//
// BaniDB has no line-type field, so the rule uses BaniDB's own English: a
// heading's translation always ends with ":" ("Pauree:", "Aasaa, Fifth Mehla:")
// and a heading has no verse number (॥੧॥). In SGGS that alone is exact, except
// Mool Mantar ("… By Guru's Grace:"), which stays searchable. Elsewhere (Dasam,
// Vaaran) some real verses also end with ":", so only lines of 1–3 words count.
import 'package:sqlite3/sqlite3.dart';

const _rule = '''
  rtrim(translation_en_bdb) LIKE '%:'
  AND gurmukhi NOT GLOB '*॥[੦-੯]*'
  AND gurmukhi NOT LIKE 'ੴ ਸਤਿ ਨਾਮੁ%'
  AND (source_id = 'G'
       OR length(trim(gurmukhi)) - length(replace(trim(gurmukhi), ' ', '')) <= 2)
''';

void main(List<String> args) {
  final paths = args.isNotEmpty
      ? args
      : ['assets/database/shabads_offline.sqlite', 'assets/database/nitnem_offline.sqlite'];
  for (final path in paths) {
    final db = sqlite3.open(path);
    final hasColumn = db.select('PRAGMA table_info(verses)').any((c) => c['name'] == 'is_heading');
    if (!hasColumn) db.execute('ALTER TABLE verses ADD COLUMN is_heading INTEGER NOT NULL DEFAULT 0');
    db.execute('UPDATE verses SET is_heading = CASE WHEN $_rule THEN 1 ELSE 0 END');
    final perSource = db.select('SELECT source_id, SUM(is_heading) n FROM verses GROUP BY source_id');
    print('$path: headings ${perSource.map((r) => '${r['source_id']}=${r['n']}').join(', ')}');
    db.close();
  }
}
