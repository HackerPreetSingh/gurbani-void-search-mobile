// Read-only check of a built Shabad database against the live BaniDB API:
// every page of every paged source must have exactly the same lines.
// Run after bin/sync_shabads.dart and before ./tool/upload_db.sh.
//
//   dart run bin/verify_db.dart [path/to/shabads_offline.sqlite]
//
// Exit code 0 = all pages match, 1 = differences (listed), 2 = API unreachable.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:sqlite3/sqlite3.dart';

/// Paged sources and their page counts in BaniDB.
const sources = {'G': 1430, 'D': 1428, 'B': 40, 'S': 28};

Future<void> main(List<String> args) async {
  final db = sqlite3.open(args.isNotEmpty ? args.first : 'assets/database/shabads_offline.sqlite',
      mode: OpenMode.readOnly);
  final dio = Dio(BaseOptions(receiveTimeout: const Duration(seconds: 60)));
  final problems = <String>[];
  var unreachable = 0;

  for (final MapEntry(key: src, value: pages) in sources.entries) {
    stdout.write('$src: checking $pages pages… ');
    for (var start = 1; start <= pages; start += 10) {
      final batch = [for (var p = start; p < start + 10 && p <= pages; p++) p];
      await Future.wait(batch.map((page) async {
        final apiIds = await _apiVerseIds(dio, src, page);
        if (apiIds == null) {
          unreachable++;
          problems.add('$src page $page: could not be fetched from BaniDB');
          return;
        }
        final dbIds = {
          for (final r in db.select('SELECT id FROM verses WHERE source_id = ? AND ang = ?', [src, page]))
            r['id'] as int,
        };
        final missing = apiIds.difference(dbIds), extra = dbIds.difference(apiIds);
        if (missing.isNotEmpty || extra.isNotEmpty) {
          problems.add('$src page $page: BaniDB ${apiIds.length} lines, database ${dbIds.length}'
              '${missing.isEmpty ? '' : '; missing ids ${missing.take(10).join(',')}'}'
              '${extra.isEmpty ? '' : '; extra ids ${extra.take(10).join(',')}'}');
        }
      }));
    }
    stdout.writeln('done');
  }
  db.close();

  if (problems.isEmpty) {
    print('\n✅ All pages match BaniDB.');
    exit(0);
  }
  print('\n❌ ${problems.length} page(s) differ:');
  problems.forEach(print);
  exit(unreachable == problems.length ? 2 : 1);
}

/// Verse ids of one page, retried a few times; null if BaniDB never answered.
Future<Set<int>?> _apiVerseIds(Dio dio, String src, int page) async {
  for (var attempt = 0; attempt < 5; attempt++) {
    try {
      final res = await dio.get('${'https://api.banidb.com/v2'}/angs/$page/$src');
      final lines = (res.data is Map ? res.data['page'] : null) as List? ?? const [];
      return {for (final v in lines) (v['verseId'] as num).toInt()};
    } catch (_) {
      await Future<void>.delayed(Duration(seconds: 1 + attempt));
    }
  }
  return null;
}
