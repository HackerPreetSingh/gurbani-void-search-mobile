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
