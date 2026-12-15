import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/local_database.dart';
import '../domain/models/gurbani_search_result.dart';
import '../domain/services/voice_match/voice_candidates.dart';
import '../domain/services/voice_match/voice_scorer.dart';
import '../domain/services/voice_match/voice_text.dart';
import 'metadata_data_source.dart';
import 'search_result_mapper.dart';

/// Offline fuzzy matching of a spoken (recognized) line against shabads_offline.sqlite.
///
/// Stage 1 ([VoiceCandidates]): 3-letter chunks of the cleaned transcript are
/// looked up in the precomputed `voice_trigrams` table; the ~200 lines sharing
/// the most chunks become candidates. Stage 2 ([VoiceScorer]): candidates are
/// ranked by word-by-word fuzzy alignment. Index built by
/// bin/build_voice_index.dart; design notes in docs/flows/shabad/voice_search_matching.md.
class VoiceSearchRepository {
  VoiceSearchRepository(this._db, this._metadata, this._mapper);

  final LocalDatabase _db;
  final MetadataDataSource _metadata;
  final SearchResultMapper _mapper;

  bool? _available;
  VoiceCandidates? _candidates;

  /// True when the downloaded database contains a compatible voice index.
  Future<bool> isAvailable() async {
    if (_available != null) return _available!;
    try {
      final rows = await _db.read((e) => e.runSelect(
            "SELECT value FROM db_meta WHERE key = 'voice_index_version'",
            [],
          ));
      _available = rows.isNotEmpty && rows.first['value']?.toString() == '${VoiceText.version}';
    } catch (_) {
      _available = false; // older database without db_meta
    }
    return _available!;
  }

  /// [alternates]: the recognizer's other guesses for the same speech. Each guess
  /// is matched separately and every line keeps its best score, so a better
  /// second guess can still win.
  Future<List<GurbaniSearchResult>> search(
    String transcript, {
    List<String> alternates = const [],
    // Lines repeated across a Bani (e.g. Jaap Sahib's "ਨਮਸਤੰ …") could fill a
    // small list; 100 still loads in a few ms.
    int limit = 100,
    String? sourceId,
  }) async {
    final sw = Stopwatch()..start();
    final best = <int, double>{};
    var candidateTotal = 0;
    for (final guess in [transcript, ...alternates]) {
      final scored = await _scoreGuess(guess, sourceId);
      candidateTotal += scored.length;
      scored.forEach((id, score) {
        final prev = best[id];
        if (prev == null || score > prev) best[id] = score;
      });
    }
    if (best.isEmpty) return const [];
    final ranked = best.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topIds = ranked.take(limit).map((e) => e.key).toList();

    await _metadata.ensureMetadataCached();
    final rows = await _db.read((e) => e.runSelect(
          'SELECT * FROM verses WHERE id IN (${_marks(topIds.length)})',
          topIds,
        ));
    final byId = {for (final r in rows) r['id'] as int: r};
    final results = [
      for (final id in topIds)
        if (byId[id] != null) _mapper.mapRow(byId[id]!),
    ];
    print('${AppConstants.logTag} VOICE_SEARCH: "$transcript" (+${alternates.length} alternates) -> '
        '${results.length} results ($candidateTotal candidates scored) in ${sw.elapsedMilliseconds}ms');
    return results;
  }

  /// Stage 1 (shared 3-letter chunks) + stage 2 (fuzzy ranking) for one guess.
  Future<Map<int, double>> _scoreGuess(String guess, String? sourceId) async {
    final qWords = VoiceText.foldWords(guess);
    if (qWords.isEmpty) return const {};
    final qKey = qWords.join(' ');
    final codes = VoiceText.trigramCodes(qKey);

    final selector = await _ensureCandidates();
    final postingRows = await _db.read((e) => e.runSelect(
          'SELECT ids FROM voice_trigrams WHERE code IN (${_marks(codes.length)})',
          codes,
        ));
    final candidates = selector.select(postingRows.map((r) => r['ids'] as Uint8List), codes.length);
    if (candidates.isEmpty) return const {};

    final hideHeadings = await _hasHeadingColumn();
    // Amrit Keertan ('A') is a Shabad collection, not a source_id (see LocalSearchDataSource).
    final String sourceFilter;
    if (sourceId == 'A') {
      sourceFilter = await _hasAmritKeertan() ? ' AND shabad_id IN (SELECT shabad_id FROM amrit_keertan)' : ' AND 0';
    } else {
      sourceFilter = sourceId != null ? ' AND source_id = ?' : '';
    }
    final keyRows = await _db.read((e) => e.runSelect(
          'SELECT id, shabad_id, voice_key FROM verses WHERE id IN (${_marks(candidates.length)})'
          '$sourceFilter'
          '${hideHeadings ? ' AND is_heading = 0' : ''}',
          [...candidates, if (sourceId != null && sourceId != 'A') sourceId],
        ));

    // Two-line matching: a recited Tukk often runs from one line into the
    // next. Each line is also scored joined with the following line of the same
    // Shabad, and keeps the better score (the result opens at the first line).
    final nextIds = [for (final r in keyRows) (r['id'] as int) + 1];
    final nextRows = nextIds.isEmpty
        ? const <Map<String, Object?>>[]
        : await _db.read((e) => e.runSelect(
              'SELECT id, shabad_id, voice_key FROM verses WHERE id IN (${_marks(nextIds.length)})',
              nextIds,
            ));
    final next = {for (final r in nextRows) r['id'] as int: r};

    final scores = <int, double>{};
    for (final r in keyRows) {
      final id = r['id'] as int;
      final key = (r['voice_key'] as String?) ?? '';
      var s = VoiceScorer.score(qKey, qWords, key);
      final n = next[id + 1];
      final nKey = (n?['voice_key'] as String?) ?? '';
      if (n != null && n['shabad_id'] == r['shabad_id'] && nKey.isNotEmpty && key.isNotEmpty) {
        final pair = VoiceScorer.score(qKey, qWords, '$key $nKey');
        if (pair > s) s = pair;
      }
      scores[id] = s;
    }
    return scores;
  }

  Future<VoiceCandidates> _ensureCandidates() async {
    if (_candidates != null) return _candidates!;
    final rows = await _db.read((e) => e.runSelect("SELECT data FROM voice_blobs WHERE name = 'tri_counts'", []));
    return _candidates = VoiceCandidates(ByteData.sublistView(rows.first['data'] as Uint8List));
  }

  bool? _amritKeertan;

  Future<bool> _hasAmritKeertan() async {
    if (_amritKeertan != null) return _amritKeertan!;
    try {
      final rows = await _db.read((e) => e.runSelect("SELECT 1 FROM sqlite_master WHERE name = 'amrit_keertan'", []));
      return _amritKeertan = rows.isNotEmpty;
    } catch (_) {
      return _amritKeertan = false;
    }
  }

  bool? _headingColumn;

  /// Databases marked by bin/mark_headings.dart: headings never show in search.
  Future<bool> _hasHeadingColumn() async {
    if (_headingColumn != null) return _headingColumn!;
    try {
      final cols = await _db.read((e) => e.runSelect('PRAGMA table_info(verses)', []));
      return _headingColumn = cols.any((c) => c['name'] == 'is_heading');
    } catch (_) {
      return _headingColumn = false;
    }
  }

  static String _marks(int n) => List.filled(n, '?').join(',');
}
