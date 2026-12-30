// Builds plain HTML pages of the Banis for search engines (Google, Bing), plus
// robots.txt and sitemap.xml, into the finished web build. The app itself is
// drawn on a canvas, so search engines find almost no text in it; these pages
// give them the Gurbani text. Each page has a button that opens the Bani in the app.
//
//   flutter build web
//   dart run bin/build_seo_pages.dart [web build folder] [Nitnem database]
//   (defaults: build/web, assets/database/nitnem_offline.sqlite)
//
// Run by menu.sh option 3 (website deploy) after `flutter build web`.
// Pages: /banis/ (list) and /banis/<name>/ (one per Bani, SGPC Maryada Tukks,
// Gurmukhi + Hindi + English transliteration, Vishram colours like the app).
// The app uses # addresses (/#/nitnem/2), so these folders never clash with it.
// Flow: docs/flows/app/seo_pages.md
import 'dart:convert';
import 'dart:io';

import 'package:gurbani_voice_search/core/constants/app_constants.dart';
import 'package:gurbani_voice_search/features/search/domain/bani_names_en.dart';
import 'package:gurbani_voice_search/features/search/domain/models/bani.dart';
import 'package:sqlite3/sqlite3.dart';

import 'src/seo_pages.dart';

void main(List<String> args) {
  final outDir = Directory(args.isNotEmpty ? args[0] : 'build/web');
  final dbPath = args.length > 1 ? args[1] : 'assets/database/nitnem_offline.sqlite';
  if (!File('${outDir.path}/index.html').existsSync()) {
    stderr.writeln('No web build in ${outDir.path} (run "flutter build web" first).');
    exit(1);
  }
  if (!File(dbPath).existsSync()) {
    stderr.writeln('Nitnem database not found: $dbPath');
    exit(1);
  }

  final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
  try {
    final banis = <SeoBani>[];
    for (final row in db.select('SELECT id, name_pa, name_en FROM banis ORDER BY id')) {
      final id = row['id'] as int;
      final bani = Bani(id: id, namePa: row['name_pa'] as String, nameEn: row['name_en'] as String, userOrder: 0);
      final tukks = [
        for (final v in db.select('''
          SELECT bv.header, v.gurmukhi, v.transliteration, v.transliteration_hi, v.visraams
          FROM bani_verses bv JOIN verses v ON v.id = bv.verse_id
          WHERE bv.bani_id = ? AND (bv.exists_sgpc IS NULL OR bv.exists_sgpc != 0)
          ORDER BY bv.sequence_order''', [id]))
          SeoTukk(
            gurmukhi: (v['gurmukhi'] as String? ?? '').trim(),
            hindi: (v['transliteration_hi'] as String? ?? '').trim(),
            english: (v['transliteration'] as String? ?? '').trim(),
            vishrams: v['visraams'] as String?,
            isHeading: ((v['header'] as int?) ?? 0) > 0,
          ),
      ];
      if (tukks.isEmpty) continue;
      banis.add(SeoBani(id: id, namePa: bani.namePa.trim(), nameEn: BaniNamesEn.of(bani), tukks: tukks));
    }

    final ordered = SeoPages.order(banis, AppConstants.defaultBaniOrder);
    final site = SeoPages(ordered);
    final files = site.build();
    for (final entry in files.entries) {
      final file = File('${outDir.path}/${entry.key}');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(entry.value);
    }
    final pages = files.keys.where((k) => k.endsWith('.html')).length;
    final bytes = files.values.fold<int>(0, (s, v) => s + utf8.encode(v).length);
    stdout.writeln('SEO pages: $pages pages (${ordered.length} Banis), '
        '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB, robots.txt + sitemap.xml in ${outDir.path}');
  } finally {
    db.close();
  }
}
