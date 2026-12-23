import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/database/local_database.dart';
import '../../../core/di/core_providers.dart';
import '../domain/models/prakaran_models.dart';

/// All folders in [id]'s subtree (itself included), for recursive deletes.
const _subtree = '''
  WITH RECURSIVE sub(id) AS (
    SELECT ? UNION ALL SELECT p.id FROM prakarans p JOIN sub ON p.parent_id = sub.id
  )''';

class PrakaranRepository {
  /// Dragged order first; rows never moved (or added later) follow in the order added.
  static const _order = 'COALESCE(sort_order, 1000000000), created_at';

  final LocalDatabase _database;

  PrakaranRepository(this._database);

  /// Every folder (any level). Used by the "Add to Prakaran" picker.
  Future<List<Prakaran>> getPrakarans() async {
    final rows = await _database.read((executor) => executor.runSelect('SELECT * FROM prakarans ORDER BY $_order', []));
    return rows.map((r) => Prakaran.fromMap(r)).toList();
  }

  /// Top-level folders: Occasions tab (preset_id set) in their set order, the user's own newest first.
  Future<List<Prakaran>> getRootPrakarans({required bool predefined}) async {
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT * FROM prakarans WHERE parent_id IS NULL AND preset_id IS ${predefined ? 'NOT ' : ''}NULL '
          // The user's own: not-yet-moved (new) ones on top, newest first.
          'ORDER BY ${predefined ? _order : 'COALESCE(sort_order, -1), created_at DESC'}',
          [],
        ));
    return rows.map((r) => Prakaran.fromMap(r)).toList();
  }

  Future<List<Prakaran>> getSubFolders(String parentId) async {
    final rows = await _database.read((executor) => executor.runSelect(
          'SELECT * FROM prakarans WHERE parent_id = ? ORDER BY $_order',
          [parentId],
        ));
    return rows.map((r) => Prakaran.fromMap(r)).toList();
  }

  /// Creates a folder (inside [parentId] when given) and returns it. A top-level
  /// folder made on the Occasions tab ([occasion]) gets preset_id = its own id, which
  /// puts it on that tab (and lets tool/upload_db.sh publish it).
  Future<Prakaran> createPrakaran(String name, {String? parentId, bool occasion = false}) async {
    var prakaran = Prakaran.create(name, parentId: parentId);
    if (occasion && parentId == null) {
      prakaran = Prakaran(id: prakaran.id, name: name, createdAt: prakaran.createdAt, presetId: prakaran.id);
    }
    await _database.transaction((executor) => _insertFolder(executor, prakaran, null));
    return prakaran;
  }

  Future<void> renamePrakaran(String id, String newName) async {
    await _database.transaction((executor) async {
      await executor.runCustom('UPDATE prakarans SET name = ? WHERE id = ?', [newName, id]);
    });
  }

  /// Deletes the folder, its sub-folders and all their Shabad entries.
  Future<void> deletePrakaran(String id) async {
    await _database.transaction((executor) async {
      await executor.runCustom('$_subtree DELETE FROM prakaran_items WHERE prakaran_id IN (SELECT id FROM sub)', [id]);
      await executor.runCustom('$_subtree DELETE FROM prakarans WHERE id IN (SELECT id FROM sub)', [id]);
    });
  }

  Future<void> addShabadToPrakaran({
    required String prakaranId,
    required String shabadId,
    String? verseId,
    required String titleGurmukhi,
  }) async {
    await _database.transaction(
        (executor) => _insertItem(executor, prakaranId, shabadId, verseId, titleGurmukhi, DateTime.now(), null));
  }

  Future<List<PrakaranItem>> getItemsForPrakaran(String prakaranId) async {
    final rows = await _database.read((executor) => executor.runSelect(
      'SELECT * FROM prakaran_items WHERE prakaran_id = ? ORDER BY $_order, id',
      [prakaranId],
    ));
    return rows.map((r) => PrakaranItem.fromMap(r)).toList();
  }

  /// Saves a dragged order: [ids] of folders, or of Shabad entries when [items].
  Future<void> saveOrder(List<Object> ids, {bool items = false}) async {
    await _database.transaction((executor) async {
      for (var i = 0; i < ids.length; i++) {
        await executor.runCustom('UPDATE ${items ? 'prakaran_items' : 'prakarans'} SET sort_order = ? WHERE id = ?', [i, ids[i]]);
      }
    });
  }

  Future<void> removeItemFromPrakaran(int itemId) async {
    await _database.transaction((executor) async {
      await executor.runCustom('DELETE FROM prakaran_items WHERE id = ?', [itemId]);
    });
  }

  // --- PREDEFINED PRAKARANS ---

  static const _seenKey = 'prakaran_presets_seen';
  static const _versionKey = 'prakaran_presets_version';

  /// Applies predefined_prakarans.json when its `version` is newer than the last one
  /// applied; returns true when it did. The JSON is a tree of folders
  /// ({id, name, folders, shabads: [{shabad_id, verse_id, title}]}).
  ///
  /// The user's own changes always win:
  /// * New folders/Shabads are added once (keys kept in `app_metadata`), so
  ///   something the user deleted never comes back, and nothing is added inside a
  ///   folder the user deleted.
  /// * A renamed folder gets the new name only if the user hadn't renamed it.
  /// * Shabads dropped from the JSON are removed; dropped folders are removed only
  ///   when nothing of the user's is left in them (otherwise they become the
  ///   user's own).
  /// * Folders/Shabads already on the device that match a JSON entry (the
  ///   publisher's own Mac, where the JSON was made) are linked, not duplicated.
  Future<bool> syncPresets(Map<String, dynamic> json) {
    return _database.transaction((executor) async {
      Future<String?> meta(String key) async {
        final rows = await executor.runSelect('SELECT value FROM app_metadata WHERE key = ?', [key]);
        return rows.isEmpty ? null : rows.first['value'] as String;
      }

      Future<void> setMeta(String key, String value) => executor.runCustom(
            'INSERT OR REPLACE INTO app_metadata (key, value, updated_at_utc) VALUES (?, ?, ?)',
            [key, value, DateTime.now().toUtc().toIso8601String()],
          );

      final version = (json['version'] as num?)?.toInt() ?? 0;
      if (version <= (int.tryParse(await meta(_versionKey) ?? '') ?? 0)) return false;
      final seenJson = await meta(_seenKey);
      final seen = seenJson == null ? <String>{} : (jsonDecode(seenJson) as List).cast<String>().toSet();
      final folderIds = <String>{};
      final itemKeys = <String>{};
      // created_at keeps the JSON order (lists sort by it); one microsecond apart.
      var stamp = DateTime.now();
      DateTime next() => stamp = stamp.add(const Duration(microseconds: 1));

      // Everything is read once and written in a few batches: the Collections have
      // thousands of Shabads, and one query per Shabad took minutes on a phone.
      final folderByPreset = <String, Map<String, Object?>>{};
      final folderById = <String, Map<String, Object?>>{};
      for (final r in await executor.runSelect('SELECT id, name, preset_id, preset_name FROM prakarans', [])) {
        folderById[r['id'] as String] = r;
        final p = r['preset_id'] as String?;
        if (p != null) folderByPreset.putIfAbsent(p, () => r);
      }
      final linkedKeys = <String>{};
      final ownItem = <String, int>{}; // 'folderRowId/shabadId' -> id, the user's own (not from the JSON)
      final presetItems = <(int, String)>[]; // (id, preset_key)
      for (final r in await executor.runSelect('SELECT id, prakaran_id, shabad_id, preset_key FROM prakaran_items', [])) {
        final key = r['preset_key'] as String?;
        if (key != null) {
          linkedKeys.add(key);
          presetItems.add((r['id'] as int, key));
        } else {
          ownItem.putIfAbsent('${r['prakaran_id']}/${r['shabad_id']}', () => r['id'] as int);
        }
      }

      const insertFolderSql =
          'INSERT INTO prakarans (id, name, created_at, parent_id, preset_id, preset_name) VALUES (?, ?, ?, ?, ?, ?)';
      const updateFolderSql = 'UPDATE prakarans SET name = ?, preset_id = ?, preset_name = ?, parent_id = ? WHERE id = ?';
      const insertItemSql = 'INSERT INTO prakaran_items (prakaran_id, shabad_id, verse_id, title_gurmukhi, created_at, preset_key) '
          'VALUES (?, ?, ?, ?, ?, ?)';
      const linkItemSql = 'UPDATE prakaran_items SET preset_key = ? WHERE id = ?';
      const deleteItemSql = 'DELETE FROM prakaran_items WHERE id = ?';
      const statements = [insertFolderSql, updateFolderSql, insertItemSql, linkItemSql, deleteItemSql];
      final writes = <ArgumentsForBatchedStatement>[];
      void write(String sql, List<Object?> args) =>
          writes.add(ArgumentsForBatchedStatement(statements.indexOf(sql), args));

      void walk(List folders, String? parentRowId) {
        for (final f in folders.cast<Map<String, dynamic>>()) {
          final presetId = f['id'] as String;
          final name = f['name'] as String;
          folderIds.add(presetId);
          String? rowId;
          final row = folderByPreset[presetId] ?? folderById[presetId];
          if (row != null) {
            rowId = row['id'] as String;
            final userRenamed = row['preset_name'] != null && row['name'] != row['preset_name'];
            // parent_id follows the JSON, so the publisher can regroup folders.
            write(updateFolderSql, [userRenamed ? row['name'] : name, presetId, name, parentRowId, rowId]);
            seen.add('f:$presetId');
          } else if (seen.add('f:$presetId')) {
            final folder = Prakaran.create(name, parentId: parentRowId, createdAt: next());
            write(insertFolderSql, [folder.id, name, folder.createdAt.toIso8601String(), parentRowId, presetId, name]);
            rowId = folder.id;
          }
          if (rowId == null) continue; // deleted by the user
          for (final s in (f['shabads'] as List? ?? const []).cast<Map<String, dynamic>>()) {
            final shabadId = s['shabad_id'].toString();
            final key = '$presetId/$shabadId';
            itemKeys.add(key);
            if (linkedKeys.add(key)) {
              final own = ownItem.remove('$rowId/$shabadId');
              if (own != null) {
                write(linkItemSql, [key, own]);
              } else if (!seen.contains('s:$key')) {
                write(insertItemSql,
                    [rowId, shabadId, s['verse_id']?.toString(), s['title'] as String, next().toIso8601String(), key]);
              }
            }
            seen.add('s:$key');
          }
          walk(f['folders'] as List? ?? const [], rowId);
        }
      }


      walk(json['folders'] as List? ?? const [], null);

      // Shabads the publisher removed.
      for (final (id, key) in presetItems) {
        if (!itemKeys.contains(key)) write(deleteItemSql, [id]);
      }
      if (writes.isNotEmpty) await executor.runBatched(BatchedStatements(statements, writes));
      // Folders the publisher removed: delete the empty ones (deepest first, so a
      // parent emptied by it goes too); keep the rest as the user's own.
      for (var changed = true; changed;) {
        changed = false;
        for (final r in await executor.runSelect('SELECT id, preset_id FROM prakarans WHERE preset_name IS NOT NULL', [])) {
          if (folderIds.contains(r['preset_id'])) continue;
          final id = r['id'];
          final used = await executor.runSelect(
            'SELECT 1 FROM prakaran_items WHERE prakaran_id = ? UNION ALL SELECT 1 FROM prakarans WHERE parent_id = ? LIMIT 1',
            [id, id],
          );
          if (used.isEmpty) {
            await executor.runCustom('DELETE FROM prakarans WHERE id = ?', [id]);
            changed = true;
          }
        }
      }
      for (final r in await executor.runSelect('SELECT id, preset_id FROM prakarans WHERE preset_name IS NOT NULL', [])) {
        if (!folderIds.contains(r['preset_id'])) {
          await executor.runCustom('UPDATE prakarans SET preset_name = NULL WHERE id = ?', [r['id']]);
        }
      }

      await setMeta(_seenKey, jsonEncode(seen.toList()));
      await setMeta(_versionKey, '$version');
      return true;
    });
  }

  Future<void> _insertFolder(QueryExecutor executor, Prakaran p, String? presetName) => executor.runCustom(
        'INSERT INTO prakarans (id, name, created_at, parent_id, preset_id, preset_name) VALUES (?, ?, ?, ?, ?, ?)',
        [p.id, p.name, p.createdAt.toIso8601String(), p.parentId, p.presetId, presetName],
      );

  Future<void> _insertItem(QueryExecutor executor, String prakaranId, String shabadId, String? verseId, String title,
          DateTime at, String? presetKey) =>
      executor.runCustom(
        'INSERT INTO prakaran_items (prakaran_id, shabad_id, verse_id, title_gurmukhi, created_at, preset_key) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [prakaranId, shabadId, verseId, title, at.toIso8601String(), presetKey],
      );
}

/// Built-in copy of the predefined Prakarans (written by bin/export_prakarans.dart).
const predefinedPrakaransAsset = 'assets/prakarans/predefined_prakarans.json';

/// The published copy (GitHub Releases, then Vercel), or null when offline.
Future<Map<String, dynamic>?> _fetchOnlinePresets(Dio dio) async {
  for (final url in AppConstants.prakaransDownloadUrls) {
    try {
      final res = await dio
          .get<String>(url, options: Options(responseType: ResponseType.plain))
          .timeout(const Duration(seconds: 15));
      return jsonDecode(res.data!) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Predefined Prakarans: $url failed ($e)');
    }
  }
  return null;
}

final prakaranRepositoryProvider = Provider<PrakaranRepository>((ref) {
  final database = ref.watch(userTrackerDatabaseProvider);
  return PrakaranRepository(database);
});

/// Once per app run, before any folder list is read: applies the built-in copy,
/// then checks the online copy in the background (lists refresh if it was newer).
final FutureProvider<void> prakaranPresetsReadyProvider = FutureProvider<void>((ref) async {
  final repo = ref.watch(prakaranRepositoryProvider);
  try {
    final watch = Stopwatch()..start();
    final json = jsonDecode(await rootBundle.loadString(predefinedPrakaransAsset)) as Map<String, dynamic>;
    if (await repo.syncPresets(json)) {
      debugPrint('Predefined Prakarans: built-in version ${json['version']} applied in ${watch.elapsedMilliseconds} ms');
    }
  } catch (e) {
    // A bad/missing file must never block the user's own folders.
    debugPrint('Predefined Prakarans: built-in copy failed ($e)');
  }
  final dio = ref.read(dioProvider);
  unawaited(() async {
    final json = await _fetchOnlinePresets(dio);
    try {
      if (json != null && await repo.syncPresets(json) && ref.mounted) {
        ref.invalidate(rootPrakaransProvider);
        ref.invalidate(subFoldersProvider);
        ref.invalidate(prakaranItemsProvider);
        ref.invalidate(prakaransProvider);
      }
    } catch (e) {
      debugPrint('Predefined Prakarans: online copy failed ($e)');
    }
  }());
});

final prakaransProvider = FutureProvider<List<Prakaran>>((ref) async {
  await ref.watch(prakaranPresetsReadyProvider.future);
  return ref.watch(prakaranRepositoryProvider).getPrakarans();
});

/// Top-level folders; `true` = Occasions tab, `false` = My Prakarans.
final rootPrakaransProvider = FutureProvider.family<List<Prakaran>, bool>((ref, predefined) async {
  await ref.watch(prakaranPresetsReadyProvider.future);
  return ref.watch(prakaranRepositoryProvider).getRootPrakarans(predefined: predefined);
});

final subFoldersProvider = FutureProvider.family<List<Prakaran>, String>((ref, parentId) async {
  return ref.watch(prakaranRepositoryProvider).getSubFolders(parentId);
});

final prakaranItemsProvider = FutureProvider.family<List<PrakaranItem>, String>((ref, prakaranId) async {
  return ref.watch(prakaranRepositoryProvider).getItemsForPrakaran(prakaranId);
});
