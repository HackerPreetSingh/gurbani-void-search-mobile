import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/database/local_database.dart';
import 'package:gurbani_voice_search/core/database/schema/metadata_schema.dart';
import 'package:gurbani_voice_search/core/database/schema/tracker_schema.dart';
import 'package:gurbani_voice_search/features/prakaran/data/prakaran_repository.dart';

class _User extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;
  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}

/// In-memory user database with the app's schema.
class _MemDb implements LocalDatabase {
  _MemDb(this.e);
  final QueryExecutor e;
  @override
  Future<T> read<T>(Future<T> Function(QueryExecutor executor) action) => action(e);
  @override
  Future<T> transaction<T>(Future<T> Function(QueryExecutor executor) action) => action(e);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late QueryExecutor e;
  late PrakaranRepository repo;
  late Map<String, dynamic> v1;

  Future<List<String>> names(String? parentPresetId) async {
    final rows = parentPresetId == null
        ? await e.runSelect('SELECT name FROM prakarans WHERE parent_id IS NULL ORDER BY created_at', [])
        : await e.runSelect(
            'SELECT name FROM prakarans WHERE parent_id = (SELECT id FROM prakarans WHERE preset_id = ?) ORDER BY created_at',
            [parentPresetId]);
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<List<String>> shabads(String presetId) async => (await e.runSelect(
          'SELECT shabad_id FROM prakaran_items WHERE prakaran_id = (SELECT id FROM prakarans WHERE preset_id = ?) ORDER BY created_at, id',
          [presetId]))
      .map((r) => r['shabad_id'] as String)
      .toList();

  Future<String> rowId(String presetId) async =>
      (await e.runSelect('SELECT id FROM prakarans WHERE preset_id = ?', [presetId])).first['id'] as String;

  Future<List<String>> allNames() async =>
      (await e.runSelect('SELECT name FROM prakarans', [])).map((r) => r['name'] as String).toList();

  // Folder [id] anywhere in the JSON tree, and the list that holds it.
  (List, Map<String, dynamic>)? find(Map<String, dynamic> json, String id) {
    (List, Map<String, dynamic>)? walk(List folders) {
      for (final f in folders.cast<Map<String, dynamic>>()) {
        if (f['id'] == id) return (folders, f);
        final r = walk(f['folders'] as List? ?? const []);
        if (r != null) return r;
      }
      return null;
    }

    return walk(json['folders'] as List);
  }

  Map<String, dynamic> folderOf(Map<String, dynamic> json, String id) => find(json, id)!.$2;
  void removeFolder(Map<String, dynamic> json, String id) {
    final (list, folder) = find(json, id)!;
    list.remove(folder);
  }

  List<String> jsonShabads(Map<String, dynamic> json, String id) =>
      (folderOf(json, id)['shabads'] as List).map((s) => s['shabad_id'] as String).toList();

  setUp(() async {
    e = NativeDatabase.memory();
    await e.ensureOpen(_User());
    await MetadataSchema.create(e);
    await TrackerSchema.create(e);
    await TrackerSchema.ensureColumns(e);
    repo = PrakaranRepository(_MemDb(e));
    v1 = jsonDecode(File(predefinedPrakaransAsset).readAsStringSync()) as Map<String, dynamic>;
  });

  test('first run adds the built-in set in order; same version is not applied again', () async {
    expect(await repo.syncPresets(v1), isTrue);
    expect((await names(null)).first, 'Prakash Purab');
    expect((await names('prakash_purab')).take(2), ['Guru Nanak Dev Ji', 'Guru Angad Dev Ji']);
    expect(await shabads('anand_karaj'), jsonShabads(v1, 'anand_karaj'));
    expect(await shabads('anand_karaj'), containsAll(['2897', '188']));
    expect(await repo.syncPresets(v1), isFalse);
    final count = RegExp('"shabad_id"').allMatches(jsonEncode(v1)).length;
    expect((await e.runSelect('SELECT count(*) c FROM prakaran_items', [])).first['c'], count);
  });

  test('v5 -> current (Kirtan Topics from PDFs, thousands of entries): all added, user deletion kept, fast', () async {
    final v5 = jsonDecode(File('backups/collections/predefined_prakarans_v5_online_2026-12-22.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(await repo.syncPresets(v5), isTrue);
    final laavan = (await e.runSelect("SELECT id FROM prakaran_items WHERE shabad_id = '2897'", [])).first['id'] as int;
    await repo.removeItemFromPrakaran(laavan); // the user removed Laavan from Anand Karaj

    final watch = Stopwatch()..start();
    expect(await repo.syncPresets(v1), isTrue);
    watch.stop();
    final count = RegExp('"shabad_id"').allMatches(jsonEncode(v1)).length;
    expect((await e.runSelect('SELECT count(*) c FROM prakaran_items', [])).first['c'], count - 1);
    expect(await shabads('anand_karaj'), isNot(contains('2897')));
    expect(await names(null), contains('Kirtan Topics (ਕੀਰਤਨ ਪ੍ਰਕਰਣ)'));
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    // ignore: avoid_print
    print('v5 -> v${v1['version']}: $count entries in ${watch.elapsedMilliseconds} ms');
  });

  test('v6 -> current: 203 Kirtan topics regrouped into fewer folders, old ones removed, fast', () async {
    final v6 = jsonDecode(File('backups/collections/predefined_prakarans_v6_online_2026-12-23.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(await repo.syncPresets(v6), isTrue);
    final before = (await names('kirtan_topics')).length;

    final watch = Stopwatch()..start();
    expect(await repo.syncPresets(v1), isTrue);
    watch.stop();
    final kirtan = folderOf(v1, 'kirtan_topics')['folders'] as List;
    expect(before, greaterThan(kirtan.length));
    expect((await names('kirtan_topics')).length, kirtan.length); // the old topic folders are gone
    final count = RegExp('"shabad_id"').allMatches(jsonEncode(v1)).length;
    expect((await e.runSelect('SELECT count(*) c FROM prakaran_items', [])).first['c'], count);
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    // ignore: avoid_print
    print('v6 -> v${v1['version']}: $before -> ${kirtan.length} Kirtan topics, $count entries in ${watch.elapsedMilliseconds} ms');
  });

  test('an update keeps the user\'s changes and applies the publisher\'s', () async {
    await repo.syncPresets(v1);
    // The user renames Anand Karaj, removes Laavan, deletes Janam Din and adds a Shabad to Antim Ardas.
    await repo.renamePrakaran(await rowId('anand_karaj'), 'Wedding');
    final laavan = (await e.runSelect("SELECT id FROM prakaran_items WHERE shabad_id = '2897'", [])).first['id'] as int;
    await repo.removeItemFromPrakaran(laavan);
    await repo.deletePrakaran(await rowId('janam_din'));
    await repo.addShabadToPrakaran(prakaranId: await rowId('antim_ardas'), shabadId: '777', titleGurmukhi: 'x');

    final v2 = jsonDecode(jsonEncode(v1)) as Map<String, dynamic>..['version'] = v1['version'] + 1;
    folderOf(v2, 'anand_karaj')
      ..['name'] = 'Anand Karaj Sahib'
      ..['shabads'].add({'shabad_id': '999', 'title': 'new'});
    folderOf(v2, 'bandi_chhor_diwas')['name'] = 'Bandi Chhor Diwas (Diwali)';
    removeFolder(v2, 'gurta_gaddi_diwas');
    removeFolder(v2, 'antim_ardas');
    expect(await repo.syncPresets(v2), isTrue);

    final all = await allNames();
    expect(all, contains('Wedding')); // the user's name wins
    expect(all, contains('Bandi Chhor Diwas (Diwali)')); // untouched by the user: renamed
    expect(all, isNot(contains('Janam Din (Birthday)'))); // deleted by the user: not back
    expect(all, isNot(contains('Gurta Gaddi Diwas'))); // dropped, nothing of the user's: removed
    // Laavan stays removed; the new one is added.
    expect(await shabads('anand_karaj'), [...jsonShabads(v1, 'anand_karaj').where((s) => s != '2897'), '999']);
    // Antim Ardas was dropped but holds the user's Shabad: kept with only that one.
    expect(await shabads('antim_ardas'), ['777']);
  });

  test('a folder the publisher moves to another parent moves, keeping its Shabads', () async {
    await repo.syncPresets(v1);
    final v2 = jsonDecode(jsonEncode(v1)) as Map<String, dynamic>..['version'] = v1['version'] + 1;
    final maghi = folderOf(v2, 'maghi');
    removeFolder(v2, 'maghi');
    (v2['folders'] as List).add(maghi);
    await repo.syncPresets(v2);
    expect(await names(null), contains(maghi['name']));
    expect(await shabads('maghi'), jsonShabads(v1, 'maghi'));
  });

  test('the publisher\'s own folders and Shabads are linked, not duplicated', () async {
    await repo.syncPresets(v1);
    final vaisakhi = await repo.createPrakaran('Vaisakhi', occasion: true);
    await repo.addShabadToPrakaran(prakaranId: vaisakhi.id, shabadId: '41000', titleGurmukhi: 'x');
    expect((await repo.getRootPrakarans(predefined: true)).map((p) => p.name), contains('Vaisakhi'));

    final v2 = jsonDecode(jsonEncode(v1)) as Map<String, dynamic>..['version'] = v1['version'] + 1;
    (v2['folders'] as List).add({
      'id': vaisakhi.id,
      'name': 'Vaisakhi',
      'shabads': [
        {'shabad_id': '41000', 'title': 'x'},
      ],
    });
    await repo.syncPresets(v2);
    expect((await e.runSelect("SELECT count(*) c FROM prakarans WHERE name = 'Vaisakhi'", [])).first['c'], 1);
    expect(
        (await e.runSelect('SELECT preset_key FROM prakaran_items WHERE prakaran_id = ?', [vaisakhi.id])).single['preset_key'],
        '${vaisakhi.id}/41000');
  });
}
