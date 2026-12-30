import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../domain/models/gurbani_search_result.dart';
import '../domain/providers/search_providers.dart';
import '../domain/services/gurmukhi_processor.dart';
import '../domain/services/gurmukhi_search_text.dart';
import '../domain/services/voice_match/voice_scorer.dart';
import '../domain/services/voice_match/voice_text.dart';

/// Search screen's source dropdown: 'G', 'D', 'B', 'S', or null for all
/// sources (the default; not remembered across app restarts).
class SearchSourceNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? sourceId) => state = sourceId;
}

final searchSourceProvider = NotifierProvider<SearchSourceNotifier, String?>(SearchSourceNotifier.new);

class SearchViewModel extends Notifier<AsyncValue<PunjabiSearchResponse?>> {
  @override
  AsyncValue<PunjabiSearchResponse?> build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _cancelToken?.cancel();
    });
    return const AsyncValue.data(null);
  }

  Timer? _debounceTimer;
  CancelToken? _cancelToken;
  int _searchVersion = 0;
  String _lastQuery = '';
  bool _isHistoryMode = false;

  bool get isHistoryMode => _isHistoryMode;

  /// The last voice search (re-run as voice when the source changes).
  List<String>? _lastVoice;

  String? get _source => ref.read(searchSourceProvider);

  /// Runs the current search again (e.g. after choosing another source).
  Future<void> refresh() async {
    if (_isHistoryMode) return;
    final voice = _lastVoice;
    if (voice != null) {
      await voiceSearch(voice.first, alternates: voice.sublist(1));
    } else if (_lastQuery.trim().length >= 3) {
      await _performSearch(_lastQuery);
    }
  }

  Future<void> toggleHistoryMode() async {
    _isHistoryMode = !_isHistoryMode;
    if (_isHistoryMode) {
      await loadHistory();
    } else {
      if (_lastQuery.length >= 3) {
        await _performSearch(_lastQuery);
      } else {
        state = const AsyncValue.data(null);
      }
    }
  }

  void onQueryChanged(String query) {
    if (_lastQuery == query) return;
    _lastQuery = query;
    _lastVoice = null;
    _debounceTimer?.cancel();
    _cancelToken?.cancel();
    _isHistoryMode = false;

    if (query.trim().length < 3) {
      state = const AsyncValue.data(null);
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 200), () => _performSearch(query));
  }

  /// Searches a finished voice transcript with the fuzzy matcher.
  ///
  /// Returns false when the fuzzy path is unavailable (switched off in
  /// [AppConstants.useFuzzyVoiceSearch], or the downloaded database has no voice
  /// index yet); the transcript then goes through the normal initials search.
  /// Must set [_lastQuery] before the first await so that the search bar update
  /// that follows does not trigger a second (initials) search.
  Future<bool> voiceSearch(String transcript, {List<String> alternates = const []}) async {
    _lastQuery = transcript;
    _lastVoice = [transcript, ...alternates];
    _debounceTimer?.cancel();
    _cancelToken?.cancel();
    _isHistoryMode = false;
    _searchVersion++;
    final currentVersion = _searchVersion;
    state = const AsyncValue.loading();

    // Website: the voice index file (downloaded at the mic tap). Gurmukhi only;
    // English (Roman) words and a failed download use the first-letter search below.
    if (kIsWeb && AppConstants.useFuzzyVoiceSearch && _gurmukhi.hasMatch(transcript)) {
      try {
        final results = await ref.read(webVoiceSearchProvider).search(
              transcript,
              alternates: alternates,
              sourceId: _source,
            );
        if (results != null) {
          if (currentVersion == _searchVersion) {
            state = AsyncValue.data(PunjabiSearchResponse(
              status: PunjabiSearchStatus.complete,
              query: transcript,
              results: results,
              source: 'Voice',
            ));
          }
          return true;
        }
      } catch (e, st) {
        if (currentVersion == _searchVersion) state = AsyncValue.error(e, st);
        return true;
      }
    }

    final repo = ref.read(voiceSearchRepositoryProvider);
    if (kIsWeb || !AppConstants.useFuzzyVoiceSearch || !await repo.isAvailable()) {
      // No voice index (web, or an older downloaded database): fall back to the
      // first-letter search. A spoken sentence must be reduced to its folded first
      // letters (ਐਸੇ ਗੁਰ ਕੋ… → ਅਗਕ…), which is what both the local index and the
      // BaniDB API expect. The search bar keeps showing the spoken text.
      final initials = GurmukhiProcessor.extractPunjabiInitials(transcript);
      await _initialsThenFuzzyRank(
        initials.length >= 2 ? initials : transcript,
        [transcript, ...alternates],
        currentVersion,
      );
      return false;
    }
    try {
      final results = await repo.search(transcript, alternates: alternates, sourceId: _source);
      if (currentVersion == _searchVersion) {
        state = AsyncValue.data(PunjabiSearchResponse(
          status: PunjabiSearchStatus.complete,
          query: transcript,
          results: results,
          source: 'Voice',
        ));
      }
    } catch (e, st) {
      if (currentVersion == _searchVersion) state = AsyncValue.error(e, st);
    }
    return true;
  }

  static final _gurmukhi = RegExp('[਀-੿]');

  /// Fallback voice search (web, or a database without the voice index):
  /// first-letter search finds the candidates, then they are re-ranked by the
  /// same fuzzy scorer the offline voice index uses, so the closest line is #1.
  Future<void> _initialsThenFuzzyRank(String searchText, List<String> guesses, int version) async {
    _cancelToken = CancelToken();
    try {
      final res = await ref.read(punjabiSearchRepositoryProvider).search(
            GurmukhiSearchText.parseQuery(searchText),
            cancelToken: _cancelToken,
            sourceId: _source,
          );
      final folded = [
        for (final g in guesses)
          if (VoiceText.foldWords(g).isNotEmpty) (VoiceText.fold(g), VoiceText.foldWords(g)),
      ];
      double best(GurbaniSearchResult r) {
        final lineKey = VoiceText.fold(r.gurmukhi);
        var top = double.negativeInfinity;
        for (final (key, words) in folded) {
          final s = VoiceScorer.score(key, words, lineKey);
          if (s > top) top = s;
        }
        return top;
      }

      final scored = [for (final r in res.results) (r, best(r))]..sort((a, b) => b.$2.compareTo(a.$2));
      if (version == _searchVersion) {
        state = AsyncValue.data(PunjabiSearchResponse(
          status: res.status,
          query: res.query,
          results: [for (final s in scored) s.$1],
          source: res.source,
        ));
      }
    } catch (e, st) {
      if (version == _searchVersion && e is! DioException) state = AsyncValue.error(e, st);
    }
  }

  Future<void> _performSearch(String rawQuery) async {
    final query = GurmukhiSearchText.parseQuery(rawQuery);
    
    _searchVersion++;
    final currentVersion = _searchVersion;
    _cancelToken?.cancel();
    _cancelToken = CancelToken();

    state = const AsyncValue.loading();
    try {
      final res = await ref.read(punjabiSearchRepositoryProvider).search(
        query,
        cancelToken: _cancelToken,
        sourceId: _source,
        // "Starts with" results show first; the rest are added when ready.
        onQuickResults: (quick) {
          if (currentVersion == _searchVersion) state = AsyncValue.data(quick);
        },
      );
      
      if (currentVersion == _searchVersion) {
        state = AsyncValue.data(res);
      }
    } catch (e, st) {
      if (currentVersion == _searchVersion && e is! DioException) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> loadHistory() async {
    _searchVersion++;
    final currentVersion = _searchVersion;

    state = const AsyncValue.loading();
    try {
      final results = await ref.read(punjabiSearchRepositoryProvider).getHistory();
      if (currentVersion == _searchVersion) {
        state = AsyncValue.data(PunjabiSearchResponse(
          status: PunjabiSearchStatus.complete,
          query: 'History',
          results: results,
        ));
      }
    } catch (e, st) {
      if (currentVersion == _searchVersion) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> clearHistory() async {
    await ref.read(punjabiSearchRepositoryProvider).clearHistory();
    if (_isHistoryMode) {
      await loadHistory();
    }
  }

  Future<void> addToHistory(GurbaniSearchResult result) async {
    await ref.read(punjabiSearchRepositoryProvider).addToHistory(result, _lastQuery);
    // If we are currently in history mode, refresh the list immediately
    if (_isHistoryMode) {
      await loadHistory();
    }
  }
}

final searchViewModelProvider = NotifierProvider<SearchViewModel, AsyncValue<PunjabiSearchResponse?>>(
  () => SearchViewModel(),
);
