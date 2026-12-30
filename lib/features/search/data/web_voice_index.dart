// Pure Dart (no Flutter imports): used by the website and by
// bin/build_web_voice_index.dart, which builds and checks the file.
import 'dart:typed_data';

import '../domain/models/gurbani_search_result.dart';
import '../domain/services/voice_match/voice_candidates.dart';
import '../domain/services/voice_match/voice_scorer.dart';
import '../domain/services/voice_match/voice_text.dart';

/// The website's voice index: every Tukk (no headings) with what a search result
/// shows, held in memory. Matching is the app's offline voice search
/// ([VoiceSearchRepository]): 3-letter chunks pick ~200 candidates
/// ([VoiceCandidates]), [VoiceScorer] ranks them, each Tukk also scored joined
/// with the next Tukk of its Shabad. The 3-letter index is built here, in the
/// browser, from the folded text ([VoiceText.fold]), so the file stays small.
///
/// File (UTF-8, one record per line, tab separated):
/// ```
/// GVI <tab> 1 <tab> <VoiceText.version>     header
/// S <tab> <source id> <tab> <name>          sources
/// W <tab> <writer id> <tab> <name>          writers
/// R <tab> <raag id> <tab> <name>            raags
/// A <tab> <shabad id>,<shabad id>,...       Amrit Keertan Shabads
/// <id> <tab> <shabad id> <tab> <source id> <tab> <ang> <tab> <writer id> <tab> <raag id> <tab> <Gurmukhi>
/// ```
class WebVoiceIndex {
  WebVoiceIndex._();

  static const _format = 1;

  static String header(int voiceTextVersion) => 'GVI\t$_format\t$voiceTextVersion';

  final _sources = <String, String>{};
  final _writers = <int, String>{};
  final _raags = <int, String>{};
  final _amritKeertan = <int>{};

  late final Int32List _ids;
  late final Int32List _shabads;
  late final Int32List _angs;
  late final Int32List _writerIds;
  late final Int32List _raagIds;
  late final List<String> _sourceIds;
  late final List<String> _gurmukhi;
  late final List<String> _keys;

  /// Verse id -> row + 1 (0 = not in the index).
  late final Int32List _rowOf;

  /// 3-letter chunk code -> start in [_postings] (CSR layout: chunk c's verse ids
  /// are `_postings[_starts[c] .. _starts[c + 1]]`).
  late final Int32List _starts;
  late final Int32List _postings;
  late final VoiceCandidates _candidates;

  int get length => _ids.length;

  /// Reads the file's text and builds the 3-letter index. Pauses briefly every
  /// few thousand Tukks so a browser page stays responsive (the spinner keeps turning).
  /// Throws [FormatException] for a file of another format or [VoiceText.version].
  static Future<WebVoiceIndex> parse(String text) async {
    final idx = WebVoiceIndex._();
    final lines = text.split('\n');
    if (lines.isEmpty || lines.first.trim() != header(VoiceText.version)) {
      throw FormatException('Not a voice index for VoiceText ${VoiceText.version}', lines.firstOrNull);
    }
    final ids = <int>[], shabads = <int>[], angs = <int>[], writers = <int>[], raags = <int>[];
    final sources = <String>[], gurmukhi = <String>[], keys = <String>[];
    var maxId = 0;
    for (var i = 1; i < lines.length; i++) {
      final line = lines[i];
      if (line.isEmpty) continue;
      final f = line.split('\t');
      switch (f.first) {
        case 'S':
          idx._sources[f[1]] = f[2];
        case 'W':
          idx._writers[int.parse(f[1])] = f[2];
        case 'R':
          idx._raags[int.parse(f[1])] = f[2];
        case 'A':
          idx._amritKeertan.addAll(f[1].split(',').where((s) => s.isNotEmpty).map(int.parse));
        default:
          if (f.length < 7) continue;
          final id = int.parse(f[0]);
          if (id > maxId) maxId = id;
          ids.add(id);
          shabads.add(int.parse(f[1]));
          sources.add(f[2]);
          angs.add(int.tryParse(f[3]) ?? 0);
          writers.add(int.tryParse(f[4]) ?? -1);
          raags.add(int.tryParse(f[5]) ?? -1);
          gurmukhi.add(f[6]);
          keys.add(VoiceText.fold(f[6]));
          if (ids.length % 5000 == 0) await Future<void>.delayed(Duration.zero);
      }
    }
    idx._ids = Int32List.fromList(ids);
    idx._shabads = Int32List.fromList(shabads);
    idx._angs = Int32List.fromList(angs);
    idx._writerIds = Int32List.fromList(writers);
    idx._raagIds = Int32List.fromList(raags);
    idx._sourceIds = sources;
    idx._gurmukhi = gurmukhi;
    idx._keys = keys;
    await idx._buildChunks(maxId);
    return idx;
  }

  static const _codeCount = 129 * 129 * 129; // see VoiceText.trigramCodes

  Future<void> _buildChunks(int maxId) async {
    final rowOf = Int32List(maxId + 2);
    final triCounts = ByteData((maxId + 1) * 2);
    final counts = Int32List(_codeCount + 1);
    // Pass 1: how many Tukks have each chunk.
    for (var row = 0; row < _ids.length; row++) {
      final id = _ids[row];
      rowOf[id] = row + 1;
      final codes = VoiceText.trigramCodes(_keys[row]);
      triCounts.setUint16(id * 2, codes.length, Endian.little);
      for (final c in codes) {
        counts[c + 1]++;
      }
      if (row % 5000 == 4999) await Future<void>.delayed(Duration.zero);
    }
    for (var c = 0; c < _codeCount; c++) {
      counts[c + 1] += counts[c];
    }
    // Pass 2: fill the verse-id lists (ids ascending within each chunk).
    final postings = Int32List(counts[_codeCount]);
    final fill = Int32List.fromList(counts);
    for (var row = 0; row < _ids.length; row++) {
      for (final c in VoiceText.trigramCodes(_keys[row])) {
        postings[fill[c]++] = _ids[row];
      }
      if (row % 5000 == 4999) await Future<void>.delayed(Duration.zero);
    }
    _rowOf = rowOf;
    _starts = counts;
    _postings = postings;
    _candidates = VoiceCandidates(triCounts);
  }

  /// Best matches for the recognizer's guesses (each guess scored separately,
  /// every Tukk keeps its best score), like [VoiceSearchRepository.search].
  /// [sourceId]: 'G', 'D', 'B', 'S', 'A' (Amrit Keertan) or null for all.
  List<GurbaniSearchResult> search(
    String transcript, {
    List<String> alternates = const [],
    int limit = 100,
    String? sourceId,
  }) {
    final best = <int, double>{};
    for (final guess in [transcript, ...alternates]) {
      _scoreGuess(guess, sourceId).forEach((row, score) {
        final prev = best[row];
        if (prev == null || score > prev) best[row] = score;
      });
    }
    final ranked = best.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in ranked.take(limit)) _result(e.key)];
  }

  /// Row -> score for one guess.
  Map<int, double> _scoreGuess(String guess, String? sourceId) {
    final qWords = VoiceText.foldWords(guess);
    if (qWords.isEmpty) return const {};
    final qKey = qWords.join(' ');
    final codes = VoiceText.trigramCodes(qKey);
    final bytes = _postings.buffer.asUint8List(_postings.offsetInBytes);
    final blobs = [
      for (final c in codes)
        if (_starts[c + 1] > _starts[c]) Uint8List.sublistView(bytes, _starts[c] * 4, _starts[c + 1] * 4),
    ];
    final scores = <int, double>{};
    for (final id in _candidates.select(blobs, codes.length)) {
      final row = _rowOf[id] - 1;
      if (row < 0 || !_inSource(row, sourceId)) continue;
      final key = _keys[row];
      var s = VoiceScorer.score(qKey, qWords, key);
      // Two-Tukk matching: a recited Tukk often runs into the next one.
      final next = id + 1 < _rowOf.length ? _rowOf[id + 1] - 1 : -1;
      if (next >= 0 && _shabads[next] == _shabads[row] && key.isNotEmpty && _keys[next].isNotEmpty) {
        final pair = VoiceScorer.score(qKey, qWords, '$key ${_keys[next]}');
        if (pair > s) s = pair;
      }
      scores[row] = s;
    }
    return scores;
  }

  bool _inSource(int row, String? sourceId) {
    if (sourceId == null) return true;
    if (sourceId == 'A') return _amritKeertan.contains(_shabads[row]);
    return _sourceIds[row] == sourceId;
  }

  GurbaniSearchResult _result(int row) => GurbaniSearchResult(
        stableId: '${_ids[row]}',
        shabadId: '${_shabads[row]}',
        gurmukhi: _gurmukhi[row],
        sourceName: _sources[_sourceIds[row]] ?? 'Unknown',
        writerName: _writers[_writerIds[row]],
        raagName: _raags[_raagIds[row]],
        ang: _angs[row] > 0 ? _angs[row] : null,
        displayOrder: 0,
        match: SearchResultMatch.initial,
      );
}
