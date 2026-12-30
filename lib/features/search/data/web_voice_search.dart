import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/models/gurbani_search_result.dart';
import 'web_voice_fetch.dart';
import 'web_voice_index.dart';

/// Voice search on the website: the voice index file ([WebVoiceIndex]) is
/// downloaded at the first mic tap (while the user is still speaking), kept in
/// memory for the visit and in the browser's cache after that (the address is
/// pinned to a commit, so it never changes).
class WebVoiceSearch {
  WebVoiceSearch({Future<String> Function(String url)? fetch}) : _fetch = fetch ?? fetchVoiceIndexText;

  final Future<String> Function(String url) _fetch;
  Future<WebVoiceIndex?>? _loading;

  /// Starts the download if it hasn't started yet (or failed last time).
  Future<WebVoiceIndex?> warmUp() => _loading ??= _load();

  Future<WebVoiceIndex?> _load() async {
    for (final url in AppConstants.webVoiceIndexUrls) {
      final sw = Stopwatch()..start();
      try {
        final text = await _fetch(url).timeout(const Duration(seconds: 40));
        final fetched = sw.elapsedMilliseconds;
        final index = await WebVoiceIndex.parse(text);
        debugPrint('${AppConstants.logTag} WEB_VOICE_INDEX: ${index.length} Tukks from $url '
            '(download $fetched ms, index ${sw.elapsedMilliseconds - fetched} ms)');
        return index;
      } catch (e) {
        debugPrint('${AppConstants.logTag} WEB_VOICE_INDEX: $url failed: $e');
      }
    }
    _loading = null; // try again at the next voice search
    return null;
  }

  /// Ranked results, or null when the index could not be loaded (the caller then
  /// uses the first-letter search).
  Future<List<GurbaniSearchResult>?> search(
    String transcript, {
    List<String> alternates = const [],
    String? sourceId,
  }) async {
    final index = await warmUp();
    if (index == null) return null;
    final sw = Stopwatch()..start();
    final results = index.search(transcript, alternates: alternates, sourceId: sourceId);
    debugPrint('${AppConstants.logTag} VOICE_SEARCH (web): "$transcript" (+${alternates.length} alternates) -> '
        '${results.length} results in ${sw.elapsedMilliseconds} ms');
    return results;
  }
}
