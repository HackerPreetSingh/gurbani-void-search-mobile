import 'package:dio/dio.dart';
import '../models/gurbani_search_result.dart';
import '../models/punjabi_search_query.dart';

import '../models/shabad_navigation.dart';

abstract interface class PunjabiSearchRepository {
  Future<PunjabiSearchResponse> search(
    PunjabiSearchQuery query, {
    int limit = 500,
    CancelToken? cancelToken,
    /// Only this source ('G', 'D', 'B', 'S'); null = all.
    String? sourceId,
    /// Called early with the fast "starts with" results, before the slower
    /// "anywhere in the Tukk" results are added (local search only).
    void Function(PunjabiSearchResponse quick)? onQuickResults,
  });

  Future<List<GurbaniSearchResult>> getLocalShabad(
    String shabadId, {
    CancelToken? cancelToken,
  });

  Future<List<GurbaniSearchResult>> getVersesForAng(int ang, String sourceId);

  Future<ShabadNavigation> getShabadNavigation(String shabadId);

  Future<void> addToHistory(GurbaniSearchResult result, String query);
  
  Future<List<GurbaniSearchResult>> getHistory();

  Future<void> clearHistory();
}
