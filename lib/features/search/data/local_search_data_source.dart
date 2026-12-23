import '../../../core/database/contains_index.dart';
import '../../../core/database/local_database.dart';
import '../domain/models/gurbani_search_result.dart';
import '../domain/models/shabad_navigation.dart';

class LocalSearchDataSource {
  /// Columns the search results list needs. The translations (~9 texts per
  /// line) are loaded only when a Shabad is opened.
  static const _resultColumns =
      'id, shabad_id, gurmukhi, source_id, writer_id, raag_id, ang, verse_order';

  LocalSearchDataSource(this._database, this._nitnemDatabase, this._userDatabase, this._userDataReady);
  final LocalDatabase _database;
  final LocalDatabase _nitnemDatabase;

  /// user_tracker.sqlite: search history lives here, not in the downloadable
  /// Shabad database, so a database update never erases it.
  final LocalDatabase _userDatabase;

  /// Completes once old history was moved to [_userDatabase] (UserDataMigration).
  final Future<void> _userDataReady;

  Future<List<Map<String, dynamic>>> search({
    required String condition,
    required List<dynamic> parameters,
    int limit = 500,
    String? orderBy,
    String? sourceId,
    /// An "anywhere in the Tukk" search (LIKE '%…%' on initials_pa, initials_en
    /// or first_letter_str only): uses the contains index when the database has it.
    bool contains = false,
  }) async {
    // Contains index (verses_fts, bin/add_search_index.dart): same Tukks, found
    // through the index instead of reading every Tukk. Older databases don't
    // have it and use the plain condition.
    final indexS = contains && await _hasContainsIndex(_database);
    final indexN = contains && sourceId == null && await _hasContainsIndex(_nitnemDatabase);
    String match(bool index) => index ? ContainsIndex.match(condition) : condition;

    // Search screen's source dropdown: one source only (the Nitnem database is
    // then skipped). Amrit Keertan ('A') is a collection of Shabads from other
    // sources: matched through the amrit_keertan table (built by sync_shabads).
    var sourceFilter = '';
    if (sourceId == 'A') {
      sourceFilter = await _hasAmritKeertan()
          ? ' AND shabad_id IN (SELECT shabad_id FROM amrit_keertan)'
          : ' AND 0';
    } else if (sourceId != null) {
      sourceFilter = ' AND source_id = ?';
      parameters = [...parameters, sourceId];
    }
    // [AI_GUARD:PERMANENT_LOG] Deep logging for search query execution (Multi-DB).
    final startTime = DateTime.now();
    try {
      final orderClause = orderBy ?? '''
          (CASE WHEN source_id = 'G' THEN 0 ELSE 1 END) ASC,
          id ASC
      ''';

      // Headings ("ਆਸਾ ਮਹਲਾ ੫ ॥") never show in search (bin/mark_headings.dart).
      final hideS = await _noHeadings(_database);
      final hideN = await _noHeadings(_nitnemDatabase);

      // 1 + 2. Shabad DB and Nitnem DB are searched at the same time.
      final shabadFuture = _database.read((executor) => executor.runSelect('''
        SELECT $_resultColumns
        FROM verses
        WHERE (${match(indexS)})$sourceFilter$hideS
        ORDER BY $orderClause
        LIMIT ?
      ''', [...parameters, limit]));
      final nitnemFuture = sourceId != null ? Future.value(const <Map<String, Object?>>[]) : _nitnemDatabase.read((executor) => executor.runSelect('''
        SELECT $_resultColumns
        FROM verses
        WHERE (${match(indexN)})$sourceFilter$hideN
        ORDER BY $orderClause
        LIMIT ?
      ''', [...parameters, limit]));

      // Future.wait (not record .wait) so a failure keeps its own error message.
      final both = await Future.wait([shabadFuture, nitnemFuture]);
      final shabadResults = both[0];
      final nitnemResults = both[1];

      // 3. Combine with tagging (to know which DB to load the shabad from later)
      final all = [
        ...shabadResults,
        ...nitnemResults
      ];

      final duration = DateTime.now().difference(startTime).inMilliseconds;
      print('[GURBANI_LOG] [${DateTime.now()}] [local_search_data_source.dart] DB_SEARCH_HIT: Shabad(${shabadResults.length}), Nitnem(${nitnemResults.length}) in ${duration}ms');
      
      return all;
    } catch (e) {
      print('[GURBANI_LOG] [${DateTime.now()}] [local_search_data_source.dart] DB_SEARCH_ERROR: $e');
      // Reported by the repository (after trying BaniDB) instead of looking
      // like "no results".
      rethrow;
    }
  }

  Future<bool>? _amritKeertan;

  /// Older databases have no amrit_keertan table.
  Future<bool> _hasAmritKeertan() => _amritKeertan ??= _database
      .read((e) => e.runSelect("SELECT 1 FROM sqlite_master WHERE name = 'amrit_keertan'", []))
      .then((rows) => rows.isNotEmpty)
      .catchError((_) => false);

  final _containsIndex = <LocalDatabase, Future<bool>>{};

  /// True when the database has the contains index and this SQLite can use it
  /// (FTS5 trigram). A yes is remembered; a no is checked again next time (a
  /// tiny query), so an updated database is used without restarting the app.
  Future<bool> _hasContainsIndex(LocalDatabase db) => _containsIndex[db] ??= db
      .read((e) => e.runSelect(ContainsIndex.probeSql, []))
      .then((_) => true, onError: (_) {
        _containsIndex.remove(db);
        return false;
      });

  final _headingColumn = <LocalDatabase, Future<bool>>{};

  /// ' AND is_heading = 0' when the database marks headings (older ones don't).
  Future<String> _noHeadings(LocalDatabase db) async {
    final has = await (_headingColumn[db] ??= db
        .read((e) => e.runSelect('PRAGMA table_info(verses)', []))
        .then((cols) => cols.any((c) => c['name'] == 'is_heading'))
        .catchError((_) => false));
    return has ? ' AND is_heading = 0' : '';
  }

  Future<List<Map<String, dynamic>>> getLocalShabad(String shabadId) async {
    final sId = int.tryParse(shabadId) ?? 0;
    
    // Virtual IDs (999,999+) always go to Nitnem DB
    if (sId >= 999999) {
       return await _fetchFromDb(_nitnemDatabase, sId);
    }
    
    // Otherwise try Shabad DB
    final res = await _fetchFromDb(_database, sId);
    if (res.isNotEmpty) return res;

    // Last resort fallback to Nitnem DB
    return await _fetchFromDb(_nitnemDatabase, sId);
  }

  Future<List<Map<String, dynamic>>> _fetchFromDb(LocalDatabase db, int sId) async {
    final startTime = DateTime.now();
    try {
      if (sId == 0) return [];
      print('[GURBANI_LOG] [${DateTime.now()}] [local_search_data_source.dart] DB_FETCH_START: shabadId=$sId from ${db.dbName}');
      
      final results = await db.read((executor) => executor.runSelect('''
        SELECT *
        FROM verses
        WHERE shabad_id = ? 
        ORDER BY id ASC
      ''', [sId]));
      
      final duration = DateTime.now().difference(startTime).inMilliseconds;
      print('[GURBANI_LOG] [${DateTime.now()}] [local_search_data_source.dart] DB_FETCH_COMPLETE: Found ${results.length} verses in ${duration}ms');
      
      return results;
    } catch (e) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getVersesForAng(int ang, String sourceId) async {
    final startTime = DateTime.now();
    try {
      print('[GURBANI_LOG] [${DateTime.now()}] [local_search_data_source.dart] DB_ANG_FETCH_START: ang=$ang, sourceId=$sourceId');
      
      final results = await _database.read((executor) => executor.runSelect('''
        SELECT *
        FROM verses
        WHERE source_id = ? AND ang = ?
        ORDER BY id ASC
      ''', [sourceId, ang]));
      
      final duration = DateTime.now().difference(startTime).inMilliseconds;
      print('[GURBANI_LOG] [${DateTime.now()}] [local_search_data_source.dart] DB_ANG_FETCH_COMPLETE: Found ${results.length} verses in ${duration}ms');
      
      return results;
    } catch (e) {
      print('[GURBANI_LOG] [${DateTime.now()}] [local_search_data_source.dart] DB_ANG_FETCH_ERROR: $e');
      return [];
    }
  }

  Future<void> addToHistory(GurbaniSearchResult result, String query) async {
    final sId = int.tryParse(result.shabadId ?? '');
    if (sId == null) return;
    await _userDataReady;
    await _userDatabase.transaction((executor) async {
      await executor.runCustom(
        'INSERT OR REPLACE INTO search_history (shabad_id, query, gurmukhi, source_name, raag_name, writer_name, ang, viewed_at_utc, verse_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          sId, 
          query, 
          result.gurmukhi, 
          result.sourceName, 
          result.raagName, 
          result.writerName, 
          result.ang, 
          DateTime.now().toUtc().toIso8601String(),
          result.stableId,
        ],
      );
    });
  }

  Future<List<Map<String, dynamic>>> getHistory() async {
    await _userDataReady;
    return await _userDatabase.read((executor) => executor.runSelect('''
      SELECT * FROM search_history ORDER BY viewed_at_utc DESC
    ''', []));
  }

  Future<void> clearHistory() async {
    await _userDataReady;
    await _userDatabase.transaction((executor) async {
      await executor.runCustom('DELETE FROM search_history');
    });
  }

  Future<ShabadNavigation> getShabadNavigation(String shabadId) async {
    final sId = int.tryParse(shabadId) ?? 0;
    if (sId == 0) return const ShabadNavigation();

    // Determine which DB to use
    final db = sId >= 999999 ? _nitnemDatabase : _database;

    try {
      final rows = await db.read((executor) => executor.runSelect(
        'SELECT source_id FROM shabads WHERE id = ?', [sId]
      ));

      if (rows.isEmpty) return const ShabadNavigation();
      final sourceId = rows.first['source_id'] as String;

      final prev = await db.read((executor) => executor.runSelect(
        'SELECT id FROM shabads WHERE source_id = ? AND id < ? ORDER BY id DESC LIMIT 1',
        [sourceId, sId]
      ));

      final next = await db.read((executor) => executor.runSelect(
        'SELECT id FROM shabads WHERE source_id = ? AND id > ? ORDER BY id ASC LIMIT 1',
        [sourceId, sId]
      ));

      return ShabadNavigation(
        previousId: prev.isNotEmpty ? prev.first['id'].toString() : null,
        nextId: next.isNotEmpty ? next.first['id'].toString() : null,
      );
    } catch (e) {
      return const ShabadNavigation();
    }
  }
}
