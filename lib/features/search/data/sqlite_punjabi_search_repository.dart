import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../domain/models/gurbani_search_result.dart';
import '../domain/models/punjabi_search_query.dart';
import '../domain/models/shabad_navigation.dart';
import '../domain/repositories/punjabi_search_repository.dart';
import 'local_search_data_source.dart';
import 'remote_search_data_source.dart';
import 'metadata_data_source.dart';
import 'search_result_mapper.dart';
import '../domain/services/gurmukhi_processor.dart';
import '../domain/services/search_query_builder.dart';
import '../domain/services/search_response_processor.dart';

class SqlitePunjabiSearchRepository implements PunjabiSearchRepository {
  SqlitePunjabiSearchRepository(
    this._localDataSource,
    this._remoteDataSource,
    this._metadataDataSource,
    this._mapper,
  );

  final LocalSearchDataSource _localDataSource;
  final RemoteSearchDataSource _remoteDataSource;
  final MetadataDataSource _metadataDataSource;
  final SearchResultMapper _mapper;

  @override
  Future<PunjabiSearchResponse> search(
    PunjabiSearchQuery query, {
    int limit = 500,
    CancelToken? cancelToken,
    String? sourceId,
    void Function(PunjabiSearchResponse quick)? onQuickResults,
  }) async {
    (Object, StackTrace)? localError;
    try {
      await _metadataDataSource.ensureMetadataCached();
      
      // Full-word Roman phrases (voice transcripts like "maangau raam te ik daan")
      // are reduced to word initials ("mrtid") so they hit the indexed
      // initials_en column. Typed initials are left untouched.
      final romanPhraseInitials = GurmukhiProcessor.romanPhraseInitials(query.raw);
      final String raw = romanPhraseInitials ?? query.raw.replaceAll(RegExp(r'\s+'), '');
      final isPunjabiQuery = !_isRoman(raw);

      const operators = {'+', '-', '*', '"', '\''};
      bool hasOperators = query.raw.split('').any((c) => operators.contains(c));

      // Multi-word Gurmukhi (spoken or pasted) must map to per-word first letters,
      // not every consonant of the sentence.
      final bool isGurmukhiPhrase =
          isPunjabiQuery && !hasOperators && query.raw.trim().split(RegExp(r'\s+')).length > 1;
      final charCodeQuery = isGurmukhiPhrase
          ? GurmukhiProcessor.generateFirstLetterStr(query.raw)
          : GurmukhiProcessor.queryToFirstLetterStr(romanPhraseInitials ?? query.raw);

      final Map<int, Map<String, dynamic>> rowMap = {};

      void addRows(List<Map<String, dynamic>> newRows) {
        for (final r in newRows) {
          final id = r['id'] as int;
          rowMap.putIfAbsent(id, () => r);
        }
      }

      PunjabiSearchResponse respond() => PunjabiSearchResponse(
            status: PunjabiSearchStatus.complete,
            query: query,
            results: SearchResponseProcessor.filterAndPrioritize(
              rowMap.values.map((r) => _mapper.mapRow(r)).toList(),
            ),
            source: 'Local',
          );

      // The "starts with" searches use an index (a few ms); the "anywhere in
      // the Tukk" ones scan every Tukk (~140,000), so show the first ones
      // straight away. A newer search (user kept typing) stops the old one.
      bool cancelled() => cancelToken?.isCancelled == true;
      void showQuick() {
        if (onQuickResults != null && rowMap.isNotEmpty && !cancelled()) onQuickResults(respond());
      }

      // 1. Primary Punjabi Initial Search (Prefix + Substring)
      if (isPunjabiQuery) {
        final paQuery = GurmukhiProcessor.extractPunjabiInitials(query.raw);
        if (paQuery.isNotEmpty) {
          // Prefix matches on initials_pa (TOP PRIORITY). GLOB, not LIKE: SQLite
          // can only use the column's index for a GLOB prefix (~300x faster).
          final prefixRows = await _localDataSource.search(
            condition: 'initials_pa GLOB ?',
            parameters: ['$paQuery*'],
            limit: limit,
            sourceId: sourceId,
          );
          addRows(prefixRows);
          showQuick();
          if (cancelled()) return respond();

          // Substring matches on initials_pa
          final substringRows = await _localDataSource.search(
            condition: 'initials_pa LIKE ?',
            parameters: ['%$paQuery%'],
            limit: limit,
            sourceId: sourceId,
            contains: true,
          );
          addRows(substringRows);
        }
      }

      // 2. Primary English Phonetic Prefix & Substring Search (for Roman/English Queries)
      if (!isPunjabiQuery) {
        // initials_en is stored in lowercase, so upper-case spelling variants
        // (s/S, k/K, ...) are duplicates: LIKE already ignored case.
        final variations = {
          for (final v in GurmukhiProcessor.generatePhoneticVariations(raw)) v.toLowerCase(),
        }.toList();

        if (variations.isNotEmpty) {
          // A. Combined Prefix Query for ALL Variations. GLOB uses the index
          // (LIKE scanned every line).
          final prefixConditions = variations.map((_) => 'initials_en GLOB ?').join(' OR ');
          final prefixParams = variations.map((v) => '$v*').toList();
          final prefixRows = await _localDataSource.search(
            condition: '($prefixConditions)',
            parameters: prefixParams,
            limit: limit,
            sourceId: sourceId,
          );
          addRows(prefixRows);
          showQuick();
          if (cancelled()) return respond();

          // B. Combined Substring Query for ALL Variations
          final subConditions = variations.map((_) => 'initials_en LIKE ?').join(' OR ');
          final subParams = variations.map((v) => '%$v%').toList();
          final subRows = await _localDataSource.search(
            condition: '($subConditions)',
            parameters: subParams,
            limit: limit,
            sourceId: sourceId,
            contains: true,
          );
          addRows(subRows);
        }
      }

      if (cancelled()) return respond();

      // 3. ASCII & Bindi Search on first_letter_str
      if (hasOperators) {
        final queryObj = SearchQueryBuilder.buildOperatorQuery(charCodeQuery);
        final opRows = await _localDataSource.search(
          condition: queryObj['condition'],
          parameters: queryObj['parameters'],
          limit: limit,
            sourceId: sourceId,
        );
        addRows(opRows);
      } else {
        final bindiQuery = SearchQueryBuilder.buildBindiQuery(charCodeQuery);
        
        String? orderBy;
        if (raw.length < 3) {
          orderBy = 'LENGTH(first_letter_str) ASC, id ASC';
        }

        final bindiRows = await _localDataSource.search(
          condition: bindiQuery['condition'],
          parameters: bindiQuery['parameters'],
          limit: limit,
          sourceId: sourceId,
          orderBy: orderBy,
          contains: true, // first_letter_str LIKE '%…%' only
        );
        addRows(bindiRows);
      }

      if (rowMap.isNotEmpty) return respond();
    } catch (e, st) {
      // Try BaniDB below; if that fails too, report this error instead of
      // a misleading "No results found".
      localError = (e, st);
      debugPrint('[GURBANI_LOG] LOCAL_SEARCH_ERROR: $e');
    }

    if (cancelToken?.isCancelled == true) {
      return PunjabiSearchResponse(status: PunjabiSearchStatus.complete, query: query, results: [], source: 'Local');
    }

    try {
      final verses = await _remoteDataSource.search(query, limit: limit, cancelToken: cancelToken);
      return PunjabiSearchResponse(
        status: PunjabiSearchStatus.complete,
        query: query,
        results: verses.map((v) => _mapper.mapApi(v)).toList(),
        source: 'BaniDB',
      );
    } catch (e) {
      if (localError != null) Error.throwWithStackTrace(localError.$1, localError.$2);
      return PunjabiSearchResponse(status: PunjabiSearchStatus.complete, query: query, results: [], source: 'BaniDB');
    }
  }

  @override
  Future<List<GurbaniSearchResult>> getLocalShabad(
    String shabadId, {
    CancelToken? cancelToken,
  }) async {
    try {
      await _metadataDataSource.ensureMetadataCached();
      final rows = await _localDataSource.getLocalShabad(shabadId);
      if (rows.isNotEmpty) return rows.map((r) => _mapper.mapRow(r)).toList();
    } catch (_) {}

    try {
      final data = await _remoteDataSource.getShabad(shabadId, cancelToken: cancelToken);
      if (data == null) return [];
      final Map<String, dynamic>? shabadInfo = data['shabadInfo'] as Map<String, dynamic>?;
      final List verses = data['verses'] ?? [];
      return verses.map((v) => _mapper.mapApi(v, shabadInfo: shabadInfo)).toList();
    } catch (_) {}
    return [];
  }

  @override
  Future<List<GurbaniSearchResult>> getVersesForAng(int ang, String sourceId) async {
    try {
      await _metadataDataSource.ensureMetadataCached();
      final rows = await _localDataSource.getVersesForAng(ang, sourceId);
      if (rows.isNotEmpty) return rows.map((r) => _mapper.mapRow(r)).toList();
    } catch (_) {}

    // No offline database (web): BaniDB online.
    try {
      final verses = await _remoteDataSource.getAng(ang, sourceId);
      return verses.map((v) => _mapper.mapApi(v)).toList();
    } catch (_) {}
    return [];
  }

  @override
  Future<ShabadNavigation> getShabadNavigation(String shabadId) => 
      _localDataSource.getShabadNavigation(shabadId);

  @override
  Future<void> addToHistory(GurbaniSearchResult result, String query) => 
      _localDataSource.addToHistory(result, query);

  @override
  Future<List<GurbaniSearchResult>> getHistory() async {
    final rows = await _localDataSource.getHistory();
    return rows.map((r) => _mapper.mapHistoryRow(r)).toList();
  }

  @override
  Future<void> clearHistory() => _localDataSource.clearHistory();

  bool _isRoman(String input) => RegExp(r'^[a-zA-Z0-9\s+-]+$').hasMatch(input);
}
